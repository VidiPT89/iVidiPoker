import SwiftUI

struct LobbyView: View {
    @EnvironmentObject private var preferences:Preferences
    @EnvironmentObject private var store:TableStore
    @AppStorage("opponents") private var opponents=3
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:28) {
                HStack {
                    VStack(alignment:.leading,spacing:10) {
                        Text(preferences.text("O TEU CLUBE DE POKER","YOUR POKER CLUB")).font(.caption.weight(.bold)).tracking(3).foregroundStyle(Brand.amber)
                        Text(preferences.text("Vamos a jogo.","Let’s play."))
                            .font(.system(size:44,weight:.medium,design:.serif))
                        Text(preferences.text("Escolhe a mesa. Nós damos as cartas.","Choose your table. We’ll deal the cards."))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    BrandMark(size:64)
                }.padding(.vertical,12)
                practiceTable
                HStack(spacing:14) {
                    Image(systemName:"lock.shield").font(.title2).foregroundStyle(Brand.amber)
                    VStack(alignment:.leading,spacing:5) {
                        Text(preferences.text("Joga em qualquer lado","Play anywhere")).font(.subheadline.bold())
                        Text(preferences.text("Tudo corre neste dispositivo, sem conta nem internet. A mesa fica guardada quando fechas a app.","Everything runs on this device, with no account or internet. Your table is kept when you close the app.")).font(.subheadline).foregroundStyle(.secondary)
                    }
                }.padding(.vertical,12)
                Divider()
                HStack {Text("NO LIMIT HOLD’EM").tracking(2);Spacer();Text(preferences.text("Fichas virtuais · Blinds 10 / 20","Virtual chips · Blinds 10 / 20"))}.font(.caption).foregroundStyle(.secondary)
                CreditLinks().frame(maxWidth:.infinity).padding(.top,12)
            }.padding(28).frame(maxWidth:1000).frame(maxWidth:.infinity)
        }.overlay {if store.busy {ProgressView().padding(24).background(.regularMaterial,in:RoundedRectangle(cornerRadius:16))}}
        .disabled(store.busy)
    }
    private var practiceTable: some View {
        VStack(alignment:.leading,spacing:20) {
            Image(systemName:"suit.spade.fill").font(.title).foregroundStyle(Brand.amber)
            Text(preferences.text("Apura o instinto","Sharpen your instinct")).font(.system(.title,design:.serif))
            Text(preferences.text("Joga contra adversários do computador que apostam, aumentam, pagam e desistem. Sem limite de tempo.","Play computer opponents that bet, raise, call and fold. No time limit."))
                .foregroundStyle(.secondary).frame(minHeight:44,alignment:.top)
            HStack(spacing:10) {ForEach(TableStore.botNames.prefix(opponents),id:\.self) {Text(String($0.prefix(1))).font(.system(.headline,design:.serif)).frame(width:42,height:42).background(Brand.amber.opacity(0.12),in:Circle())};Spacer();Text("2 000").font(.system(.title2,design:.rounded,weight:.bold)).foregroundStyle(Brand.amber)}.frame(height:50)
            Stepper(value:$opponents,in:1...TableStore.botNames.count) {Text(preferences.text("Adversários: ","Opponents: ")+String(opponents)).monospacedDigit()}
            Button {Task {await store.create(opponents:opponents,name:preferences.text("Tu","You"))}} label:{Label(preferences.text("Sentar à mesa","Take a seat"),systemImage:"play.fill")}.buttonStyle(GoldButton())
        }.frame(maxWidth:.infinity,alignment:.leading).panel()
    }
}
