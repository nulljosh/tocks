import SwiftUI

struct TimersView: View {
    @Environment(Store.self) private var store
    @Environment(AlarmScheduler.self) private var scheduler
    @AppStorage("hidden") private var hidden = Hidden()
    @State private var h = 0
    @State private var m = 5
    @State private var s = 0
    @State private var label = ""
    @State private var intervals = false
    @State private var rest = 30
    @State private var rounds = 8
    @AppStorage("tmSpeak") private var speak = false
    private static let rests = [10, 15, 20, 30, 45, 60, 90, 120, 180, 300]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 0) {
                        wheel($h, 0..<24, "hours"); wheel($m, 0..<60, "min"); wheel($s, 0..<60, "sec")
                    }
                    LabeledContent("Label") { TextField("Label", text: $label, prompt: Text("Timer")).labelsHidden().multilineTextAlignment(.trailing) }
                    if !hidden[.intervals] { Toggle("Intervals", isOn: $intervals).toggleStyle(.switch) }
                    if intervals && !hidden[.intervals] {
                        Picker("Rest", selection: $rest) { ForEach(Self.rests, id: \.self) { Text(Clockwork.durationText(TimeInterval($0))).tag($0) } }
                        Picker("Rounds", selection: $rounds) { ForEach(2...20, id: \.self) { Text("\($0)").tag($0) } }
                    }
                    if !hidden[.speak] { Toggle("Speak", isOn: $speak).toggleStyle(.switch) }
                    HStack {
                        Spacer()
                        Button("Start") { let on = intervals && !hidden[.intervals]; store.startTimer(TimeInterval(h * 3600 + m * 60 + s), label: label, rest: on ? TimeInterval(rest) : nil, rounds: on ? rounds : nil) }
                            .face(.title3).frame(width: 84, height: 84).background(.green.opacity(0.2), in: Circle()).foregroundStyle(.green)
                            .buttonStyle(.plain).disabled(h + m + s == 0)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }
                if !store.timers.isEmpty {
                    Section("Running") {
                        ForEach(store.timers) { t in
                            TimelineView(.periodic(from: .now, by: 0.25)) { ctx in TimerRow(timer: t, now: ctx.date) }
                        }
                        .onDelete { store.timers.remove(atOffsets: $0) }
                    }
                }
                if !store.presets.isEmpty {
                    Section("Presets") {
                        ForEach(store.presets, id: \.self) { r in saved(r) { EmptyView() } }
                            .onDelete { store.presets.remove(atOffsets: $0) }
                    }
                }
                if !store.recents.isEmpty && !hidden[.recents] {
                    Section("Recents") {
                        ForEach(store.recents, id: \.self) { r in
                            saved(r) {
                                Button("Pin") { if !store.presets.contains(r) { store.presets.append(r) } }
                                    .buttonStyle(.bordered).buttonBorderShape(.capsule).disabled(store.presets.contains(r))
                            }
                        }
                    }
                }
                if !hidden[.routines] { RoutineSection(dur: TimeInterval(h * 3600 + m * 60 + s), label: $label) }
                if !hidden[.countdowns] { CountdownSection() }
            }
            .readableColumn()
            .barTitle("Timers")
            .onChange(of: store.timers) { Task { await scheduler.syncTimers(store) } }
        }
    }

    /// A recent or preset timer row: its length, its label (and rounds), any extra button, then Start.
    private func saved(_ r: Recent, @ViewBuilder extra: () -> some View) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(Clockwork.timerText(r.dur)).face(.title, .light)
                Text((r.label.isEmpty ? Clockwork.durationText(r.dur) : r.label) + (r.rounds.map { " · " + String(localized: "\($0) rounds") } ?? "")).face(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            extra()
            Button("Start") { store.start(r) }.buttonStyle(.bordered).buttonBorderShape(.capsule).tint(.green)
        }
    }

    private func wheel(_ v: Binding<Int>, _ r: Range<Int>, _ unit: String) -> some View {
        Picker(LocalizedStringKey(unit), selection: v) { ForEach(r, id: \.self) { Text(verbatim: "\($0) \(String(localized: String.LocalizationValue(unit)))").tag($0) } }
            .labelsHidden()   // the unit is in every item; a label beside it said it twice on the Mac
            #if os(iOS)
            .pickerStyle(.wheel)
            #endif
            .frame(maxWidth: .infinity)
    }
}

struct TimerRow: View {
    @Environment(Store.self) private var store
    @AppStorage("tmSpeak") private var speak = false
    let timer: TimerItem
    let now: Date
    var body: some View {
        let left = timer.remaining(now)
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(.secondary.opacity(0.2), lineWidth: 5)
                Circle().trim(from: 0, to: max(0, left) / timer.dur).stroke(Color.tocks, style: .init(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            }
            .frame(width: 48, height: 48)
            VStack(alignment: .leading) {
                Text(Clockwork.timerText(left)).face(.title, .light).monospacedDigit()
                Text([timer.steps.map { Clockwork.stepText($0, timer.step ?? 0) }, timer.rounds.map { (timer.phase == "rest" ? String(localized: "Rest") : String(localized: "Work")) + " " + String(localized: "\(timer.round ?? 1) of \($0)") }, timer.label.isEmpty ? nil : timer.label, timer.end.map { String(localized: "Ends \($0.formatted(date: .omitted, time: .shortened))") } ?? String(localized: "Paused")]
                    .compactMap { $0 }.joined(separator: " · ")).face(.subheadline).foregroundStyle(.secondary)
                Button { store.addMinute(timer.id) } label: { Text(verbatim: "+1 " + String(localized: "min")) }
                    .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.small).accessibilityLabel("Add 1 minute")
            }
            Spacer()
            Button(timer.end == nil ? "Resume" : "Pause") { pause() }.buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
        // ponytail: an interval rolls on only while the app is open; closed, each phase ends as its own AlarmKit timer alert.
        // initial: one that ended while the app was closed is cleared too, not left at 00:00.
        .onChange(of: left <= 0, initial: true) { _, done in
            guard done, let end = timer.end else { return }
            if end < .now.addingTimeInterval(-600) || !store.advance(timer.id) { store.timers.removeAll { $0.id == timer.id } }
            else if speak, let t = store.timers.first(where: { $0.id == timer.id }) {
                Chime.say(t.steps.map { Clockwork.stepText($0, t.step ?? 0) } ?? Clockwork.cueText(phase: t.phase ?? "work", round: t.round ?? 1, rounds: t.rounds ?? 1))
            }
        }
    }
    private func pause() {
        guard let i = store.timers.firstIndex(where: { $0.id == timer.id }) else { return }
        var t = store.timers[i]
        if let end = t.end { t.left = end.timeIntervalSinceNow; t.end = nil } else { t.end = .now.addingTimeInterval(t.left) }
        store.timers[i] = t
    }
}

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var exporting = false
    @State private var importing = false
    @State private var note: String?
    @AppStorage("accent", store: Accent.defaults) private var accent: Accent = .blue
    @AppStorage("face") private var face: Face = .system
    @AppStorage("hidden") private var hidden = Hidden()
    @AppStorage("tmSpeak") private var speak = false
    @Environment(AlarmScheduler.self) private var scheduler
    @State private var hex = ""
    @AppStorage("worldTop") private var top: WorldTop = .map

    var body: some View {
        NavigationStack {
            Page {
                if ProStore.canSell { Section { ProRow() } footer: { ProFooter() } }
                LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                Link("tocks.jaybulb.com", destination: URL(string: "https://tocks.jaybulb.com/")!)
                Section {
                    VStack(alignment: .leading) {
                        Text("Accent Color")
                        HStack(spacing: 0) {
                            ForEach(Accent.order, id: \.self) { a in
                                Button { accent = a } label: {
                                    Circle().fill(a.color).frame(width: 28, height: 28)
                                        .overlay { if a == accent { Circle().strokeBorder(.background, lineWidth: 2).padding(2) } }
                                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain).accessibilityLabel(Text(a.name)).accessibilityAddTraits(a == accent ? .isSelected : [])
                            }
                            // The system's picker: grid, spectrum, sliders and saved colours.
                            ColorPicker("Custom", selection: Binding { accent.color } set: { c in
                                let r = c.resolve(in: EnvironmentValues())
                                func b(_ v: Float) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
                                accent = .custom(b(r.red) << 16 | b(r.green) << 8 | b(r.blue))
                            }, supportsOpacity: false).labelsHidden().frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                    LabeledContent("Hex") {
                        TextField("Hex", text: $hex, prompt: Text(verbatim: "#0A5FD6")).labelsHidden().multilineTextAlignment(.trailing).monospaced().autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.characters)
                            #endif
                            .onChange(of: hex) { if let a = Accent(rawValue: hex), case .custom = a, a != accent { accent = a } }
                    }
                    .onChange(of: accent, initial: true) { if case .custom = accent { if Accent(rawValue: hex) != accent { hex = accent.rawValue } } else { hex = "" } }
                    Picker("Font", selection: $face) { Text(verbatim: "San Francisco").tag(Face.system); Text(verbatim: "Helvetica Neue").tag(Face.helvetica) }
                    Picker("Top of World Clock", selection: $top) { ForEach(WorldTop.allCases, id: \.self) { Text($0.name).tag($0) } }
                }
                Section {
                    ForEach(Feature.allCases, id: \.self) { f in
                        Toggle(f.name, isOn: Binding { !hidden[f] } set: { hide(f, !$0) }).tint(.green)
                    }
                } header: { Text("Show").solidHeader() } footer: { Text("Turn off what you don’t use and it’s gone from the app. Turning off Sleep also turns off its alarm.") }
                Section {
                    Button("Export Backup") { exporting = true }
                    Button("Import Backup") { importing = true }
                } header: { Text("Backup").solidHeader() } footer: { Text("One file with your alarms, cities and timers. Works with Tocks on the web too.") }
                if let note { Text(note).foregroundStyle(.secondary) }
                Section { Text("Everything stays on this device. No account, no tracking.").foregroundStyle(.secondary) }
            }
            .barTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .fileExporter(isPresented: $exporting, document: BackupFile(data: store.backup()), contentType: .json, defaultFilename: "tocks-backup") { _ in }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get(), ok = url.startAccessingSecurityScopedResource()
                    defer { if ok { url.stopAccessingSecurityScopedResource() } }
                    let n = try store.restore(Data(contentsOf: url))
                    note = "Restored \(n.alarms) alarms and \(n.cities) cities"
                } catch { note = error.localizedDescription }
            }
        }
    }

    /// Nothing hidden keeps running: the sleep alarm goes off, noise stops, timers go quiet.
    private func hide(_ f: Feature, _ on: Bool) {
        hidden[f] = on
        guard on else { return }
        switch f {
        case .sleep: store.sleep.on = false; Task { await scheduler.sync(store) }
        case .sounds: SleepSounds.shared.stop()
        case .speak: speak = false
        default: break
        }
    }
}

import UniformTypeIdentifiers
struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
