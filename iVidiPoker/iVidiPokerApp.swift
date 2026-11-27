import SwiftUI

@main struct iVidiPokerApp: App {
    @StateObject private var preferences = Preferences()
    @StateObject private var records = Records()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(preferences).environmentObject(records)
                .preferredColorScheme(preferences.scheme).tint(Brand.amber)
                #if os(macOS)
                .frame(minWidth: 760, minHeight: 680)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1080, height: 820)
        #endif
    }
}

struct RootView: View {
    @EnvironmentObject private var preferences: Preferences
    @EnvironmentObject private var records: Records
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var store = DuelStore()
    @State private var splash = true
    @State private var settings = false
    @State private var rules = false
    @State private var confirmLeave = false
    var body: some View {
        ZStack {
            CanvasBackground()
            if splash { splashView.transition(.opacity) }
            else {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        if store.game != nil {
                            Button { confirmLeave = true } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                                .accessibilityLabel(preferences.text("Sair do duelo", "Leave the duel"))
                        }
                        BrandMark(size: 34)
                        Text("iVidiPoker").font(.system(.title3, design: .rounded, weight: .bold))
                        Spacer()
                        Button { rules = true } label: { Image(systemName: "questionmark.circle").frame(width: 44, height: 44) }
                            .accessibilityLabel(preferences.text("Como jogar", "How to play"))
                        Button { settings = true } label: { Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44) }
                            .accessibilityLabel(preferences.text("Definições", "Settings"))
                    }.buttonStyle(.plain).padding(.horizontal, 20).padding(.vertical, 6)
                    Divider().opacity(0.5)
                    if let game = store.game { DuelView(game: game) } else { HomeView() }
                }.transition(.opacity)
            }
        }
        .environmentObject(store)
        .onAppear {
            store.records = records; store.reduceMotion = reduceMotion
            #if DEBUG
            let arguments = UserDefaults.standard
            if let scene = arguments.string(forKey: "scene") {
                splash = false
                if scene == "rules" { rules = true } else { store.prepare(scene: scene) }
            }
            #endif
        }
        .onChange(of: reduceMotion) { _, value in store.reduceMotion = value }
        .task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.45)) { splash = false }
        }
        .sheet(isPresented: $settings) { SettingsView().preferredColorScheme(preferences.scheme) }
        .sheet(isPresented: $rules) { RulesView().preferredColorScheme(preferences.scheme) }
        .confirmationDialog(preferences.text("Sair deste duelo?", "Leave this duel?"), isPresented: $confirmLeave, titleVisibility: .visible) {
            Button(preferences.text("Sair", "Leave"), role: .destructive) { store.leave() }
            Button(preferences.text("Continuar a jogar", "Keep playing"), role: .cancel) {}
        } message: { Text(preferences.text("Os pontos deste duelo perdem-se.", "This duel's points will be lost.")) }
    }
    private var splashView: some View {
        VStack(spacing: 24) {
            Spacer()
            BrandMark(size: 220).shadow(color: Brand.amber.opacity(0.18), radius: 40)
            Text(preferences.text("DUELO DE MÃOS", "HAND DUEL")).font(.caption.weight(.semibold)).tracking(6).foregroundStyle(Brand.amber)
            Spacer()
            CreditLinks().padding(.bottom, 36)
        }.padding(24)
    }
}
