import SwiftUI

enum AppTab: String, CaseIterable { case world, alarms, stopwatch, timers }

struct RootView: View {
    @AppStorage("tab") private var tab: AppTab = .world
    @AppStorage("hidden") private var hidden = Hidden()
    @State private var settings = UserDefaults.standard.bool(forKey: "settings")   // `-settings YES`, for tests
    @Environment(Store.self) private var store
    @ObservedObject private var pro = ProStore.shared
    var body: some View {
        TabView(selection: $tab) {
            if !hidden[.world] { SwiftUI.Tab("World Clock", systemImage: "globe", value: AppTab.world) { WorldView(settings: $settings) } }
            SwiftUI.Tab("Alarms", systemImage: "alarm.fill", value: AppTab.alarms) { AlarmsView(settings: $settings) }
            if !hidden[.stopwatch] { SwiftUI.Tab("Stopwatch", systemImage: "stopwatch.fill", value: AppTab.stopwatch) { StopwatchView() } }
            if !hidden[.timers] { SwiftUI.Tab("Timers", systemImage: "timer", value: AppTab.timers) { TimersView() } }
        }
        .face(.body)
        .sheet(isPresented: $settings) { SettingsView() }   // here, so hiding a tab does not close it
        .onChange(of: Feature(rawValue: tab.rawValue).map { hidden[$0] } ?? false, initial: true) { _, gone in if gone { tab = .alarms } }
        .proPlans($pro.showingPlans)
        .onOpenURL { url in Links.handle(url, tab: $tab, store: store) }
    }
}

/// tocks://timer?d=10m, tocks://alarm?t=07:30&label=Gym, tocks://tab/alarms (horula:// still works). Same idea as the web's #timer=10m links.
enum Links {
    static func handle(_ url: URL, tab: Binding<AppTab>, store: Store) {
        let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func v(_ k: String) -> String? { q.first { $0.name == k }?.value }
        switch url.host {
        case "tab": if let t = AppTab(rawValue: url.lastPathComponent) { tab.wrappedValue = t }
        case "timer":
            tab.wrappedValue = .timers
            if let d = Clockwork.parseDuration(v("d") ?? "") { store.startTimer(d, label: String((v("label") ?? "").prefix(40))) }
        case "alarm":
            tab.wrappedValue = .alarms
            let t = (v("t") ?? "").count == 4 ? "0" + v("t")! : v("t") ?? ""
            if t.wholeMatch(of: /([01]\d|2[0-3]):[0-5]\d/) != nil, !store.alarms.contains(where: { $0.time == t && $0.days.isEmpty && $0.on }) {
                store.alarms.append(AlarmItem(time: t, label: String((v("label") ?? "").prefix(40))))
                store.alarms.sort { $0.time < $1.time }
            }
        default: break
        }
    }
}
