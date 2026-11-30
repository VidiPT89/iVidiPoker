import SwiftUI

struct TableView: View {
    let table:PokerTable
    @EnvironmentObject private var preferences:Preferences
    @EnvironmentObject private var store:TableStore
    @State private var raiseAmount=40.0
    @State private var confirmLeave=false
    @State private var confirmFold=false
    @State private var equity:Double?
    /// False while the showdown is still being dealt and turned over, so the result never shows before the cards.
    @State private var resultShown=false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("showOdds") private var showOdds=true
    private var me:Seat? {table.players.first{$0.id==TableStore.playerID}}
    private var myTurn:Bool {table.players.indices.contains(table.actor) && table.players[table.actor].id==TableStore.playerID}
    private var call:Int {max(0,table.currentBet-(me?.bet ?? 0))}
    private var betTitle:String {table.currentBet==0 ? preferences.text("Apostar ","Bet "):preferences.text("Aumentar ","Raise ")}
    private var maxRaise:Int {(me?.stack ?? 0)+(me?.bet ?? 0)}
    private var minRaise:Int {min(maxRaise,table.currentBet+table.minRaise)}
    var body: some View {
        VStack(spacing:8) {
            header.padding(.horizontal,20).padding(.top,10)
            GeometryReader {geometry in
                TableScene(table:table,size:geometry.size,settled:resultShown)
            }.padding(.horizontal,8).padding(.bottom,8)
            // Always takes its line, so the table never changes size.
            HStack(spacing:6) {
                if let event=table.log.last, !table.betweenHands {
                        Text(event.name).fontWeight(.semibold);Text(preferences.action(event.action).lowercased())
                    if event.action=="call" || event.action=="raise" || event.action=="bet" {Text(event.amount.formatted()).monospacedDigit()}
                } else {Text(" ")}
            }.font(.caption).foregroundStyle(.secondary).id(table.version).transition(.opacity)
        }.safeAreaInset(edge:.bottom,spacing:0) {
            // The controls' full height is always reserved, so the table does not jump when they change.
            ZStack(alignment:.bottom) {
                if table.betweenHands {controls.hidden();betweenHands} else {controls}
            }
                .frame(maxWidth:952).padding(.horizontal,16).padding(.vertical,10).frame(maxWidth:.infinity).background(.regularMaterial)
        }.onChange(of:table.version) {_,_ in raiseAmount=Double(minRaise);confirmFold=false}
        .onAppear {raiseAmount=Double(minRaise)}
        .task(id:"\(oddsKey)-\(showOdds)") {await updateEquity()}
        .task(id:"\(table.hand)-\(table.phase)") {
            resultShown=false
            guard table.phase=="showdown" else {return}
            try? await Task.sleep(for:.seconds(reduceMotion ? 0:table.resultDelay))
            if !Task.isCancelled {withAnimation(.easeOut(duration:0.3)) {resultShown=true}}
        }
        #if os(iOS)
        .sensoryFeedback(.impact(weight:.medium),trigger:myTurn) {_,turn in turn}
        .sensoryFeedback(.success,trigger:resultShown) {_,shown in shown && table.winners.contains{$0.id==TableStore.playerID}}
        #endif
        .confirmationDialog(preferences.text("Sair da mesa?","Leave the table?"),isPresented:$confirmLeave,titleVisibility:.visible) {
            Button(preferences.text("Sair da mesa","Leave table"),role:.destructive) {store.leave()}
            Button(preferences.text("Cancelar","Cancel"),role:.cancel) {}
        } message:{Text(preferences.text("As fichas desta mesa não são transferidas.","Chips from this table are not carried over."))}
        .confirmationDialog(preferences.text("Podes passar sem apostar. Queres desistir?","You can check for free. Fold anyway?"),isPresented:$confirmFold,titleVisibility:.visible) {
            Button(preferences.text("Desistir","Fold"),role:.destructive) {store.action("fold")}
            Button(preferences.text("Cancelar","Cancel"),role:.cancel) {}
        }
    }
    private var header: some View {
        HStack(alignment:.center) {
            VStack(alignment:.leading,spacing:3) {
                Text(preferences.text("MESA DE TREINO","PRACTICE TABLE")).font(.caption.weight(.bold)).tracking(2).foregroundStyle(Brand.amber)
                Text(preferences.text("Mão ","Hand ")+String(table.hand)+" · "+preferences.phase(table.phase)).font(.system(.headline,design:.serif)).monospacedDigit()
            }
            Spacer()
            Button {confirmLeave=true} label:{Image(systemName:"rectangle.portrait.and.arrow.right").frame(width:44,height:44)}
                .buttonStyle(.plain).disabled(!table.betweenHands)
                .accessibilityLabel(preferences.text("Sair da mesa (entre mãos)","Leave table (between hands)"))
        }
    }
    private var handLine: some View {
        Group {
            if let me, table.handCategory>=0 && !me.folded {
                Text(preferences.category(table.handCategory)).font(.system(.subheadline,design:.serif,weight:.semibold)).foregroundStyle(Brand.amber)
            }
        }
    }
    /// Opponents still in the hand.
    private var opponentsIn:Int {table.players.filter{$0.id != TableStore.playerID && !$0.folded}.count}
    /// The share of the final pot a call must win to break even.
    private var potOdds:Double? {
        guard myTurn, call>0, let me else {return nil}
        let paid=Double(min(call,me.stack))
        return paid/(Double(table.pot)+paid)
    }
    private var oddsKey:String {"\(table.hand)-\(table.board.count)-\(opponentsIn)-\(me?.cards.count ?? 0)"}
    @ViewBuilder private var oddsLine: some View {
        if showOdds, let equity, let me, !me.folded {
            HStack(spacing:6) {
                Image(systemName:"percent").font(.caption2.weight(.bold))
                Text(preferences.text("Ganhas ~","You win ~")+equity.formatted(.percent.precision(.fractionLength(0))))
                if let potOdds {
                    Text("·").foregroundStyle(.secondary)
                    Text(preferences.text("precisas de ","you need ")+potOdds.formatted(.percent.precision(.fractionLength(0))))
                        .foregroundStyle(equity>=potOdds ? Color.green:Color.orange)
                }
                Spacer()
            }.font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
            .accessibilityElement(children:.combine)
        }
    }
    private func updateEquity() async {
        guard showOdds, let me, me.cards.count==2, !me.folded, !table.betweenHands else {equity=nil;return}
        let hole=me.cards, board=table.board, opponents=opponentsIn
        let value=await Task.detached(priority:.userInitiated) {Equity.estimate(hole:hole,board:board,opponents:opponents)}.value
        if !Task.isCancelled {equity=value}
    }
    private var resultRows: some View {
        VStack(spacing:12) {
            ForEach(table.winners,id:\.id) {winner in
                HStack {
                    Image(systemName:"crown.fill").foregroundStyle(Brand.amber)
                    Text(winner.id==TableStore.playerID ? preferences.text("Ganhaste","You won"):(table.players.first{$0.id==winner.id}?.name ?? "")).font(.headline)
                    Text(preferences.category(winner.category)).font(.caption).foregroundStyle(.secondary)
                    Spacer();Text("+\(winner.amount.formatted())").font(.system(.title3,design:.rounded,weight:.bold)).foregroundStyle(Brand.amber).monospacedDigit()
                }
            }
            ForEach(table.refunds,id:\.id) {refund in
                HStack {
                    Text(refund.id==TableStore.playerID ? preferences.text("Tu","You"):(table.players.first{$0.id==refund.id}?.name ?? ""))
                    Text(preferences.text("Aposta devolvida","Uncalled bet returned")).foregroundStyle(.secondary)
                    Spacer();Text("+\(refund.amount)")
                }.font(.caption)
            }
        }
    }
    private var betweenHands: some View {
        VStack(spacing:12) {
            if table.phase=="showdown" {
                // The result fades in once the cards are out; until then the same space says what is happening.
                ZStack {
                    Text(preferences.text("A mostrar as cartas…","Showing the cards…")).font(.subheadline).foregroundStyle(.secondary).opacity(resultShown ? 0:1)
                    resultRows.opacity(resultShown ? 1:0)
                }
            } else {
                Text(preferences.text("Os teus adversários estão prontos.","Your opponents are ready.")).font(.subheadline).foregroundStyle(.secondary)
            }
            if me?.stack==0 {Button(preferences.text("Receber 2 000 fichas","Get 2,000 chips")) {store.rebuy()}.buttonStyle(GoldButton(secondary:true))}
            Button {store.start()} label:{Label(table.phase=="waiting" ? preferences.text("Dar as cartas","Deal cards"):preferences.text("Próxima mão","Next hand"),systemImage:"suit.spade.fill")}
                .buttonStyle(GoldButton()).disabled(me?.stack==0)
        }.padding(8)
    }
    private var controls: some View {
        VStack(spacing:10) {
            oddsLine.frame(height:16)
            HStack {
                Text(myTurn ? preferences.text("A decisão é tua.","Your move."):me?.folded == true ? preferences.text("Desististe desta mão.","You folded this hand."):preferences.text("A aguardar jogada…","Waiting for a move…")).font(.subheadline.bold())
                Spacer()
                handLine
            }
            Group {
                HStack(spacing:12) {
                    Text(Int(raiseAmount).formatted()).font(.subheadline.monospacedDigit().bold()).frame(minWidth:48)
                    if maxRaise>minRaise {Slider(value:$raiseAmount,in:Double(minRaise)...Double(maxRaise),step:1).accessibilityLabel(preferences.text("Aposta total","Total bet"))} else {Spacer()}
                }.frame(height:32)
                HStack(spacing:8) {
                    Button(preferences.text("½ pote","½ pot")) {if let me {raiseAmount=Double(table.suggestedRaise(for:me,fraction:0.5))}}.frame(maxWidth:.infinity)
                    Button(preferences.text("Pote","Pot")) {if let me {raiseAmount=Double(table.suggestedRaise(for:me,fraction:1))}}.frame(maxWidth:.infinity)
                    Button("All-in") {raiseAmount=Double(maxRaise)}.frame(maxWidth:.infinity)
                }.buttonStyle(.bordered).controlSize(.small)
                .accessibilityHint(preferences.text("Seleciona o valor; confirma no botão de aposta.","Selects an amount; confirm with the betting button."))
            }.opacity(myTurn && table.canRaise ? 1:0).disabled(!(myTurn && table.canRaise)).accessibilityHidden(!(myTurn && table.canRaise))
            HStack(spacing:8) {
                Button(preferences.text("Desistir","Fold")) {
                    if call==0 {confirmFold=true} else {store.action("fold")}
                }.buttonStyle(GoldButton(secondary:true))
                Button(call==0 ? preferences.text("Passar","Check"):preferences.text("Pagar ","Call ")+min(call,me?.stack ?? 0).formatted()) {store.action(call==0 ? "check":"call")}.buttonStyle(GoldButton(secondary:table.canRaise || !myTurn))
                if table.canRaise {
                    Button(betTitle+Int(raiseAmount).formatted()) {store.action("raise",amount:Int(raiseAmount))}.buttonStyle(GoldButton())
                }
            }.disabled(!myTurn)
        }.padding(8)
    }
}

/// Where everything sits on the oval table, for a given size and number of seats.
struct TableLayout {
    let size: CGSize
    let count: Int
    var center: CGPoint { CGPoint(x: size.width/2, y: size.height/2) }
    var seatSize: CGSize { CGSize(width: min(118, size.width*0.27), height: 78) }
    var cardWidth: CGFloat { max(30, min(64, size.width*0.11, size.height*0.085)) }
    /// The felt, inset so the seats sit on the rail.
    var feltRect: CGRect { CGRect(origin: .zero, size: size).insetBy(dx: seatSize.width*0.32, dy: seatSize.height*0.42) }
    func seat(_ index: Int) -> CGPoint {
        // Degrees clockwise from the bottom. Side seats sit above or below the middle so they never cover the board.
        let angles: [Int: [Double]] = [2: [90, 270], 3: [90, 215, 325], 4: [90, 200, 270, 340], 5: [90, 155, 220, 320, 25], 6: [90, 150, 210, 270, 330, 30]]
        let degrees = angles[count]?[safe: index] ?? (90 + Double(index) * 360 / Double(max(count, 1)))
        let angle = degrees * Double.pi / 180
        let rx = size.width/2 - seatSize.width/2 - 4
        let ry = size.height/2 - seatSize.height/2 - 4
        return CGPoint(x: center.x + rx*cos(angle), y: center.y + ry*sin(angle))
    }
    /// The height of a seat with its cards; yours (seat 0) shows bigger cards.
    func seatHeight(_ index: Int) -> CGFloat { max(seatSize.height, cardWidth*(index == 0 ? 0.95 : 0.55)*1.43 + 46) }
    /// Where a player's bet sits, between the seat and the pot.
    func bet(_ index: Int) -> CGPoint {
        let from = seat(index)
        let dx = center.x - from.x, dy = center.y - from.y
        let length = max(1, (dx*dx + dy*dy).squareRoot())
        let ux = dx/length, uy = dy/length
        // Clear the seat plate whichever way the seat faces the pot.
        let clearance = abs(ux)*(seatSize.width/2 + 26) + abs(uy)*(seatHeight(index)/2 + 18)
        let distance = min(length*0.8, clearance)
        var point = CGPoint(x: from.x + ux*distance, y: from.y + uy*distance)
        // Keep bets off the board and the pot, pushing them towards the seat's side of the table.
        let middle = centreSize
        if abs(point.x - center.x) < middle.width/2 + 18 && abs(point.y - center.y) < middle.height/2 + 22 {
            point.y = center.y + (from.y < center.y ? -1 : 1) * (middle.height/2 + 26)
        }
        return point
    }
    /// The dealer button, on the felt beside the player's bet.
    func dealerButton(_ index: Int) -> CGPoint {
        let from = seat(index), to = bet(index)
        let dx = to.x - from.x, dy = to.y - from.y
        let length = max(1, (dx*dx + dy*dy).squareRoot())
        var px = -dy/length, py = dx/length
        if px < -0.01 || (abs(px) <= 0.01 && py < 0) { px = -px; py = -py }
        return CGPoint(x: to.x + px*44, y: to.y + py*30)
    }
    /// Where the pot's chips sit, above the board cards.
    var pot: CGPoint { CGPoint(x: center.x, y: center.y - centreSize.height/2 + cardWidth*0.95/2) }
    /// The pot and the five board cards in the middle of the table.
    var centreSize: CGSize { CGSize(width: cardWidth*5.48, height: cardWidth*(0.95 + 0.22 + 1.43)) }
}
/// When things happen at the showdown, so the cards are dealt before the result shows.
extension PokerTable {
    private static func street(_ index: Int) -> Int { index < 3 ? 0 : index - 2 }
    /// Seconds after an update before board card `index` slides in. An all-in run-out deals one street at a time.
    func boardDelay(_ index: Int) -> Double {
        let spread = index < 3 ? Double(index)*0.12 : 0
        guard phase == "showdown", index >= runoutFrom else { return spread }
        return 0.8 + Double(Self.street(index) - Self.street(runoutFrom))*1.0 + spread
    }
    /// Seconds after the showdown before the pot goes to the winner and the result shows.
    var resultDelay: Double {
        guard phase == "showdown" else { return 0 }
        return runoutFrom < 5 ? boardDelay(4) + 0.9 : 0.6
    }
}
private extension Array { subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil } }
private extension CGPoint { static func - (a: CGPoint, b: CGPoint) -> CGSize { CGSize(width: a.x-b.x, height: a.y-b.y) } }

private struct TableScene: View {
    let table: PokerTable
    let size: CGSize
    let settled: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Large screens draw the same table bigger, so seats, chips and cards keep their proportions.
    private var scale: CGFloat { min(1.6, max(1, min(size.width, size.height*0.75)/440)) }
    private var layout: TableLayout { TableLayout(size: CGSize(width: size.width/scale, height: size.height/scale), count: table.players.count) }
    /// Chips already gathered into the pot; bets in front of players are shown separately.
    private var collected: Int { table.betweenHands ? 0 : table.pot - table.players.reduce(0) {$0+$1.bet} }
    var body: some View {
        ZStack {
            Felt(rect: layout.feltRect)
            centre.position(layout.center)
            ForEach(Array(table.players.enumerated()), id: \.element.id) { index, seat in
                if seat.bet > 0 && !table.betweenHands {
                    BetChips(amount: seat.bet)
                        .transition(betTransition(index))
                        .position(layout.bet(index))
                }
            }
            if table.phase == "showdown" {
                ForEach(table.winners, id: \.id) { winner in
                    if let index = table.players.firstIndex(where: {$0.id == winner.id}) {
                        WinnerChips(amount: winner.amount, from: layout.pot, to: layout.bet(index), delay: max(0.5, table.resultDelay - 0.1)).id("\(table.hand)-\(winner.id)")
                    }
                }
            }
            ForEach(Array(table.players.enumerated()), id: \.element.id) { index, seat in
                SeatView(table: table, seat: seat, index: index, layout: layout, settled: settled)
                    .frame(width: layout.seatSize.width, height: layout.seatSize.height)
                    .position(layout.seat(index))
            }
            if table.hand > 0 && table.players.indices.contains(table.dealer) {
                DealerButton().position(layout.dealerButton(table.dealer))
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .scaleEffect(scale)
        .frame(width: size.width, height: size.height)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: table.version)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: table.phase)
    }
    private func betTransition(_ index: Int) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        let fromSeat = layout.seat(index) - layout.bet(index)
        let toPot = layout.pot - layout.bet(index)
        return .asymmetric(insertion: .offset(fromSeat).combined(with: .opacity),
                           removal: .offset(toPot).combined(with: .opacity).animation(.easeIn(duration: 0.45)))
    }
    private var centre: some View {
        VStack(spacing: layout.cardWidth*0.22) {
            ZStack {
                if collected > 0 {
                    VStack(spacing: 4) {
                        ChipStack(amount: collected, size: max(20, layout.cardWidth*0.42))
                        Text(table.pot.formatted()).font(.system(.caption, design: .rounded, weight: .bold)).monospacedDigit()
                            .padding(.horizontal, 8).padding(.vertical, 2).background(.black.opacity(0.45), in: Capsule()).foregroundStyle(.white)
                    }.transition(.opacity)
                }
            }.frame(height: layout.cardWidth*0.95, alignment: .bottom)
            HStack(spacing: layout.cardWidth*0.12) {
                ForEach(0..<5, id: \.self) { index in
                    ZStack {
                        RoundedRectangle(cornerRadius: layout.cardWidth*0.12).strokeBorder(.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .frame(width: layout.cardWidth, height: layout.cardWidth*1.43)
                        if index < table.board.count {
                            FlipCard(card: table.board[index], width: layout.cardWidth, delay: table.boardDelay(index) + 0.15)
                                .id("\(table.hand)-board-\(index)")
                                .transition(reduceMotion ? .opacity : .asymmetric(
                                    insertion: .offset(y: -layout.cardWidth*0.8).combined(with: .opacity).animation(.spring(response: 0.4, dampingFraction: 0.85).delay(table.boardDelay(index))),
                                    removal: .opacity.animation(.easeOut(duration: 0.2))))
                        }
                    }
                }
            }
        }
    }
}

/// The oval table: a leather rail and green felt.
private struct Felt: View {
    let rect: CGRect
    var body: some View {
        ZStack {
            Capsule().fill(LinearGradient(colors: [Color(red: 0.30, green: 0.18, blue: 0.10), Color(red: 0.14, green: 0.08, blue: 0.05)], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.45), radius: 16, y: 10)
            Capsule().fill(RadialGradient(colors: [Color(red: 0.10, green: 0.46, blue: 0.27), Color(red: 0.03, green: 0.24, blue: 0.14)], center: .center, startRadius: 10, endRadius: max(rect.width, rect.height)*0.6))
                .padding(min(rect.width, rect.height)*0.05)
            Capsule().strokeBorder(Brand.gold.opacity(0.35), lineWidth: 1.5).padding(min(rect.width, rect.height)*0.075)
            Text("iVidiPoker").font(.system(size: min(rect.width, rect.height)*0.07, weight: .semibold, design: .serif)).foregroundStyle(.white.opacity(0.07))
                .offset(y: min(rect.width, rect.height)*0.22)
        }
        .frame(width: rect.width, height: rect.height).position(x: rect.midX, y: rect.midY)
        .accessibilityHidden(true)
    }
}

private struct BetChips: View {
    let amount: Int
    var body: some View {
        VStack(spacing: 2) {
            ChipStack(amount: amount, size: 20, maxPerColumn: 6)
            Text(amount.formatted()).font(.system(size: 11, weight: .bold, design: .rounded)).monospacedDigit()
                .padding(.horizontal, 6).padding(.vertical, 1).background(.black.opacity(0.5), in: Capsule()).foregroundStyle(.white)
        }
    }
}

/// The pot sliding from the middle of the table to the winner.
private struct WinnerChips: View {
    let amount: Int
    let from: CGPoint
    let to: CGPoint
    var delay = 0.5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false
    var body: some View {
        VStack(spacing: 3) {
            ChipStack(amount: amount, size: 24)
            Text("+\(amount.formatted())").font(.system(.caption, design: .rounded, weight: .heavy)).monospacedDigit()
                .padding(.horizontal, 7).padding(.vertical, 2).background(Brand.gradient, in: Capsule()).foregroundStyle(Brand.ink)
        }
        .position(arrived ? to : from)
        .onAppear {
            if reduceMotion { arrived = true } else { withAnimation(.spring(response: 0.7, dampingFraction: 0.8).delay(delay)) { arrived = true } }
        }
    }
}

private struct SeatView: View {
    let table: PokerTable
    let seat: Seat
    let index: Int
    let layout: TableLayout
    let settled: Bool
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(TableStore.fastOpponentsKey) private var fastOpponents = false
    private var isMe: Bool { seat.id == TableStore.playerID }
    private var turn: Bool { index == table.actor }
    private var winner: Bool { table.phase == "showdown" && settled && table.winners.contains {$0.id == seat.id} }
    private var inHand: Bool { table.phase != "waiting" && !seat.folded && table.hand > 0 }
    var body: some View {
        VStack(spacing: 4) {
            cards.frame(height: cardHeight)
            plate
        }
        .opacity(seat.folded && !table.betweenHands ? 0.55 : 1)
        .accessibilityElement(children: .combine)
    }
    private var cardWidth: CGFloat { isMe ? layout.cardWidth*0.95 : layout.cardWidth*0.55 }
    private var cardHeight: CGFloat { cardWidth*1.43 }
    @ViewBuilder private var cards: some View {
        if inHand || (table.phase == "showdown" && !seat.cards.isEmpty) {
            HStack(spacing: -cardWidth*(isMe ? 0.25 : 0.45)) {
                ForEach(0..<2, id: \.self) { k in
                    Group {
                        if k < seat.cards.count {
                            // Your cards land face down and turn over; opponents' turn over at the showdown.
                            FlipCard(card: seat.cards[k], width: cardWidth, delay: isMe ? dealOrder(k)*0.09 + 0.45 : Double(k)*0.1)
                        } else { CardBack(width: cardWidth) }
                    }
                    .rotationEffect(.degrees(k == 0 ? -6 : 6))
                    .id("\(table.hand)-\(seat.id)-\(k)-\(seat.cards.isEmpty ? "down" : "up")")
                    .transition(dealTransition(k))
                }
            }
        } else { Color.clear }
    }
    private func dealTransition(_ k: Int) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        // At the showdown the opponents' cards turn over where they are.
        if table.phase == "showdown" && !isMe { return .identity }
        let seatPoint = layout.seat(index)
        let offset = CGSize(width: layout.center.x - seatPoint.x, height: layout.center.y - seatPoint.y)
        let order = dealOrder(k)
        return .asymmetric(insertion: .offset(offset).combined(with: .scale(scale: 0.6)).combined(with: .opacity)
                            .animation(.spring(response: 0.45, dampingFraction: 0.85).delay(order*0.09)),
                           removal: .opacity.animation(.easeOut(duration: 0.2)))
    }
    /// Cards go out one at a time, starting left of the dealer.
    private func dealOrder(_ k: Int) -> Double {
        let n = table.players.count
        return Double(k * n + (index - table.dealer - 1 + 2 * n) % n)
    }
    private var plate: some View {
        HStack(spacing: 7) {
            ZStack {
                Circle().fill(isMe ? Brand.gradient : LinearGradient(colors: [Color(white: 0.28), Color(white: 0.16)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 30, height: 30)
                    .overlay(Text(String(seat.name.prefix(1)).uppercased()).font(.system(.subheadline, design: .serif, weight: .bold)).foregroundStyle(isMe ? Brand.ink : .white))
                    .overlay(ThinkingRing(active: turn && seat.bot, deadline: table.deadline, fast: fastOpponents))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(isMe ? preferences.text("Tu", "You") : seat.name).font(.caption.weight(.semibold)).lineLimit(1).foregroundStyle(.white)
                HStack(spacing: 3) {
                    if !(seat.folded && !table.betweenHands) { ChipView(value: .hundred, size: 10) }
                    Text(status).font(.system(size: 12, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(seat.folded && !table.betweenHands ? .white.opacity(0.7) : Brand.gold).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(Color.black.opacity(0.72), in: Capsule())
        .overlay(Capsule().strokeBorder(winner ? Brand.gold : turn ? Brand.amber : .white.opacity(0.12), lineWidth: winner || turn ? 2 : 1))
        .shadow(color: winner ? Brand.gold.opacity(0.7) : turn ? Brand.amber.opacity(0.5) : .clear, radius: winner || turn ? 10 : 0)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: turn)
    }
    private var status: String {
        // Until the pot arrives, show the stack without the winnings.
        if table.phase == "showdown" && !settled {
            let pending = (table.winners.first {$0.id == seat.id}?.amount ?? 0) + (table.refunds.first {$0.id == seat.id}?.amount ?? 0)
            return (seat.stack - pending).formatted()
        }
        if seat.folded && !table.betweenHands { return preferences.text("Desistiu", "Folded") }
        if seat.stack == 0 && !table.betweenHands { return "All-in" }
        return seat.stack.formatted()
    }
}

private struct DealerButton: View {
    var body: some View {
        Text("D").font(.system(size: 11, weight: .black, design: .rounded)).foregroundStyle(.black)
            .frame(width: 22, height: 22)
            .background(Circle().fill(LinearGradient(colors: [.white, Color(white: 0.82)], startPoint: .top, endPoint: .bottom)))
            .overlay(Circle().strokeBorder(.black.opacity(0.25), lineWidth: 1))
            .shadow(color: .black.opacity(0.4), radius: 2, y: 1.5)
            .accessibilityHidden(true)
    }
}

/// A ring that fills while a computer player thinks.
private struct ThinkingRing: View {
    let active: Bool
    let deadline: Double
    let fast: Bool
    var body: some View {
        if active {
            TimelineView(.animation) { context in
                let think = TableStore.thinkTime(fast: fast)
                // The engine's deadline is 1.5 s out; the fast pace answers that much earlier.
                let remaining = max(0, deadline/1000 - (Room.botDelay - think) - context.date.timeIntervalSince1970)
                Circle().trim(from: 0, to: 1 - remaining/think).stroke(Brand.amber, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90)).padding(-3)
            }
        }
    }
}
