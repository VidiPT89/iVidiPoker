import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var preferences:Preferences
    @EnvironmentObject private var store:TableStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("showOdds") private var showOdds=true
    @AppStorage(TableStore.fastOpponentsKey) private var fastOpponents=false
    @State private var confirmReset=false
    var body: some View {
        NavigationStack {
            Form {
                Section(preferences.text("A tua experiência","Your experience")) {
                    Picker(preferences.text("Idioma","Language"),selection:$preferences.language) {
                        Text("Português (Portugal)").tag("pt");Text("English").tag("en")
                    }
                    Picker(preferences.text("Aparência","Appearance"),selection:$preferences.appearance) {
                        Label(preferences.text("Sistema","System"),systemImage:"circle.lefthalf.filled").tag("system")
                        Label(preferences.text("Claro","Light"),systemImage:"sun.max").tag("light")
                        Label(preferences.text("Escuro","Dark"),systemImage:"moon").tag("dark")
                    }
                }
                Section {
                    Toggle(preferences.text("Mostrar probabilidade de ganhar","Show winning chances"),isOn:$showOdds)
                    Picker(preferences.text("Ritmo dos adversários","Opponents’ pace"),selection:$fastOpponents) {
                        Text(preferences.text("Calmo","Relaxed")).tag(false);Text(preferences.text("Rápido","Fast")).tag(true)
                    }
                } header:{Text(preferences.text("Treino","Practice"))} footer:{
                    Text(preferences.text("A probabilidade é uma estimativa contra as cartas possíveis dos adversários ainda na mão. Ao pagar, compara-a com a percentagem de que precisas.","The chance is an estimate against the opponents’ possible cards. When calling, compare it with the share you need."))
                }
                Section(preferences.text("Estatísticas","Stats")) {
                    LabeledContent(preferences.text("Mãos jogadas","Hands played"),value:store.stats.handsPlayed.formatted())
                    LabeledContent(preferences.text("Mãos ganhas","Hands won"),value:store.stats.handsWon.formatted())
                    Button(preferences.text("Repor estatísticas","Reset stats"),role:.destructive) {confirmReset=true}.disabled(store.stats.handsPlayed==0)
                }
                Section(preferences.text("Sobre o iVidiPoker","About iVidiPoker")) {
                    HStack(spacing:14) {BrandMark(size:44);VStack(alignment:.leading,spacing:4) {Text("iVidiPoker").font(.headline);Text((Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "1.0")+" · Texas Hold’em").font(.caption).foregroundStyle(.secondary)}}
                    Text(preferences.text("Treino de Texas Hold’em com fichas virtuais. Sem depósitos, prémios monetários ou apostas com dinheiro real.","Texas Hold’em practice with virtual chips. No deposits, cash prizes or real-money wagering.")).font(.footnote)
                    CreditLinks().padding(.vertical,8)
                }
                Section(preferences.text("Privacidade","Privacy")) {
                    Text(preferences.text("O jogo corre todo neste dispositivo. Não há contas, não recolhemos dados e não usamos publicidade nem rastreadores. A mesa de treino fica guardada só neste dispositivo.","The game runs entirely on this device. There are no accounts, we collect no data and we use no advertising or trackers. Your practice table is stored only on this device.")).font(.footnote).foregroundStyle(.secondary)
                    Link(preferences.text("Política de privacidade","Privacy policy"),destination:URL(string:"https://github.com/VidiPT89/iVidiPoker/blob/main/PRIVACY.md")!)
                    Link(preferences.text("Contactar o criador","Contact the developer"),destination:URL(string:"mailto:ividi.dev@gmail.com")!)
                }
            }.formStyle(.grouped)
                .navigationTitle(preferences.text("Definições","Settings"))
                .toolbar {ToolbarItem(placement:.confirmationAction) {Button(preferences.text("Concluído","Done")) {dismiss()}}}
                .confirmationDialog(preferences.text("Repor as estatísticas?","Reset your stats?"),isPresented:$confirmReset,titleVisibility:.visible) {
                    Button(preferences.text("Repor","Reset"),role:.destructive) {store.resetStats()}
                    Button(preferences.text("Cancelar","Cancel"),role:.cancel) {}
                }
        }.frame(minWidth:320,minHeight:530)
        #if os(macOS)
        .frame(width:520,height:650)
        #endif
    }
}
struct RulesView: View {
    @EnvironmentObject private var preferences:Preferences
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:24) {
                    Text(preferences.text("Duas cartas.\nMuitas possibilidades.","Two cards.\nEndless possibilities.")).font(.system(size:32,weight:.medium,design:.serif))
                    rule("01",preferences.text("A melhor mão de cinco","The best five-card hand"),preferences.text("Recebes duas cartas privadas. Combina-as com as cinco cartas comuns para formar a melhor mão de cinco cartas. Podes usar zero, uma ou duas das tuas cartas.","You receive two private cards. Combine them with the five community cards to make the best five-card hand. You may use zero, one or both of your cards."))
                    rule("02",preferences.text("Quatro rondas de apostas","Four betting rounds"),preferences.text("Pré-flop, flop (três cartas), turn e river. Em cada ronda podes passar, pagar, aumentar ou desistir, conforme a aposta em jogo. O botão D identifica o dealer. As blinds são 10 e 20 fichas. Os atalhos ½ pote, Pote e All-in selecionam um valor; o botão Apostar ou Aumentar confirma a jogada.","Preflop, flop (three cards), turn and river. On each round you can check, call, raise or fold, depending on the current bet. D marks the dealer. Blinds are 10 and 20 chips. The ½ pot, Pot and All-in shortcuts select an amount; Bet or Raise confirms the move."))
                    rule("03",preferences.text("All-in e potes laterais","All-ins and side pots"),preferences.text("Podes apostar todas as tuas fichas. Só podes ganhar a parte do pote coberta pela tua aposta. Os empates dividem o pote. Um all-in inferior ao aumento mínimo nem sempre reabre o direito de aumentar.","You may bet all your chips. You can only win the portion of the pot covered by your contribution. Ties split the pot. An all-in below the minimum raise does not always reopen raising."))
                    rule("04",preferences.text("A mesa continua","The table keeps moving"),preferences.text("Joga ao teu ritmo: não há limite de tempo. Os adversários pensam cerca de um segundo e meio. Podes sair entre mãos. Sem fichas, recebe mais 2 000 antes da próxima mão. As fichas não têm valor monetário.","Play at your own pace: there is no time limit. Opponents think for about a second and a half. Leave between hands. If you run out, get another 2,000 chips before the next hand. Chips have no monetary value."))
                    rule("05",preferences.text("Pagar ou não pagar","To call or not"),preferences.text("Na tua vez, a app mostra a probabilidade de ganhares contra os adversários ainda na mão e, quando há aposta para pagar, a percentagem de que precisas: o que pagas a dividir pelo pote depois de pagares. Se a probabilidade for maior, pagar compensa a prazo (verde); se for menor, perde a prazo (laranja). Podes desligar isto nas Definições.","On your turn the app shows your chance of beating the opponents still in the hand and, when there is a bet to call, the share you need: what you pay divided by the pot after you pay. If your chance is higher, calling pays off over time (green); if lower, it loses over time (orange). You can turn this off in Settings."))
                    Divider()
                    Text(preferences.text("Mãos, da mais forte à mais fraca","Hands, strongest to weakest")).font(.headline)
                    ForEach((0...8).reversed(),id:\.self) {index in HStack {Text(String(9-index)).font(.caption.monospaced()).foregroundStyle(Brand.amber).frame(width:20);Text(preferences.category(index));Spacer();if index==8 {Text("10 J Q K A").font(.caption.monospaced()).foregroundStyle(.secondary)}}}
                    Text(preferences.text("A sequência real é a sequência de cor mais alta. O ás pode ser alto ou baixo (A 2 3 4 5).", "A royal flush is the highest straight flush. The ace can be high or low (A 2 3 4 5). ")).font(.caption).foregroundStyle(.secondary)
                }.padding(28)
            }.navigationTitle(preferences.text("Como jogar","How to play"))
                .toolbar {ToolbarItem(placement:.confirmationAction) {Button(preferences.text("Concluído","Done")) {dismiss()}}}
        }.frame(minWidth:320,minHeight:530)
        #if os(macOS)
        .frame(width:560,height:680)
        #endif
    }
    private func rule(_ number:String,_ title:String,_ body:String) -> some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {Text(number).font(.caption.monospaced()).foregroundStyle(Brand.amber);Text(title).font(.headline)}
            Text(body).font(.subheadline).foregroundStyle(.secondary).lineSpacing(4)
        }
    }
}
