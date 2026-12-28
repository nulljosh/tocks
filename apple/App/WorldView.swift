import SwiftUI

/// The analog face. The second hand sweeps every frame, like the web app; it ticks under reduced motion.
struct ClockFace: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var zone: TimeZone = .current
    var shift: TimeInterval = 0
    var hands: Color? = nil   // nightstand: red after 22:00
    var night: Bool? = nil   // set for the Mac grid: white face by day, black by night, like macOS Clock
    var body: some View {
        TimelineView(.animation(minimumInterval: still ? 1 : nil)) { ctx in
            Canvas { g, size in
                let r = min(size.width, size.height) / 2, c = CGPoint(x: size.width / 2, y: size.height / 2)
                g.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(night == nil ? .secondary.opacity(0.12) : night! ? .black : .white))
                for i in 0..<60 {
                    let a = Double(i) * .pi / 30, major = i % 5 == 0, r1 = r * (major ? 0.81 : 0.89)
                    var p = Path(); p.move(to: pt(c, a, r1)); p.addLine(to: pt(c, a, r * 0.94))
                    g.stroke(p, with: .color(night == nil ? .secondary : night! ? .white.opacity(0.6) : .black.opacity(0.5)), style: .init(lineWidth: major ? 3 : 1, lineCap: .round))
                }
                var cal = Calendar.current; cal.timeZone = zone
                let d = ctx.date.addingTimeInterval(shift), ink: Color = hands ?? (night == nil ? .primary : night! ? .white : .black)
                let s = Double(cal.component(.second, from: d)) + (still ? 0 : d.timeIntervalSince1970.truncatingRemainder(dividingBy: 1))
                let m = Double(cal.component(.minute, from: d)) + s / 60, h = Double(cal.component(.hour, from: d) % 12) + m / 60
                hand(g, c, h / 12, r * 0.5, 7, ink); hand(g, c, m / 60, r * 0.76, 5, ink)
                hand(g, c, s / 60, r * 0.86, 2, .tocks, tail: r * 0.15)
                g.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(.tocks))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
    private func pt(_ c: CGPoint, _ a: Double, _ r: Double) -> CGPoint { CGPoint(x: c.x + r * sin(a), y: c.y - r * cos(a)) }
    private func hand(_ g: GraphicsContext, _ c: CGPoint, _ turn: Double, _ len: Double, _ w: Double, _ col: Color, tail: Double = 0) {
        let a = turn * 2 * .pi
        var p = Path(); p.move(to: pt(c, a + .pi, tail)); p.addLine(to: pt(c, a, len))
        g.stroke(p, with: .color(col), style: .init(lineWidth: w, lineCap: .round))
    }
}

/// "3:12" with a small "PM", like iOS.
struct TimeText: View {
    let date: Date
    var zone: TimeZone = .current
    var size: CGFloat = 34
    var weight: Font.Weight = .light
    var body: some View {
        let f = Date.FormatStyle(timeZone: zone).hour().minute()
        let full = date.formatted(f)
        let parts = full.split(separator: " ", maxSplits: 1)
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(parts.first.map(String.init) ?? full).face(size: size, weight)
            if parts.count == 2 { Text(parts[1]).face(size: size * 0.5) }
        }
    }
}

/// What sits above your cities, picked in Settings.
enum WorldTop: String, CaseIterable {
    case map, clock, cities
    var name: LocalizedStringKey {
        switch self {
        case .map: "World Map"
        case .clock: "Clock"
        case .cities: "Cities Only"
        }
    }
}

struct WorldView: View {
    @AppStorage("hidden") private var hidden = Hidden()
    @Binding var settings: Bool
    @AppStorage("worldTop") private var top: WorldTop = .map
    @AppStorage("accent", store: Accent.defaults) private var accent: Accent = .blue   // redraws the map when it changes
    @Environment(Store.self) private var store
    @State private var adding = false
    @State private var stand = false
    @State private var detail: City?
    @State private var plan = 0.0   // 15 minute steps, -48 to 48

    var body: some View {
        NavigationStack {
            List {
                if top != .cities { Section {
                    VStack(spacing: 12) {
                        if top == .clock { ClockFace().frame(maxWidth: 200).padding(.top, 8) }
                        else { TimelineView(.everyMinute) { ctx in WorldMap(zones: store.zones, at: ctx.date.addingTimeInterval(plan * 900), pin: accent.color) } }
                        TimelineView(.periodic(from: .now, by: 1)) { ctx in
                            VStack(spacing: 6) {
                                Text(ctx.date.formatted(date: .omitted, time: .standard)).face(size: top == .map ? 34 : 52, .light).monospacedDigit()
                                Text(ctx.date.formatted(.dateTime.weekday(.wide).month(.wide).day())).foregroundStyle(.secondary)
                                if let n = store.nextAlarm(after: ctx.date) {
                                    Text("Next alarm \(n.at.formatted(.dateTime.weekday(.abbreviated).hour().minute()))").foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity).listRowBackground(Color.clear).listRowInsets(.horizontal, 0).listRowSeparator(.hidden)
                } }
                #if os(macOS)
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
                        ForEach(store.zones) { c in CityCard(city: c, shift: plan * 900) { detail = c } }
                    }
                    .listRowBackground(Color.clear)
                }
                #else
                Section {
                    ForEach(store.zones) { c in
                        // one live row per city: a TimelineView around the ForEach would merge them into one cell
                        TimelineView(.everyMinute) { ctx in
                            Button { detail = c } label: { CityRow(city: c, at: ctx.date.addingTimeInterval(plan * 900)) }.buttonStyle(.plain)
                        }
                    }
                    .onDelete { store.zones.remove(atOffsets: $0) }
                    .onMove { store.zones.move(fromOffsets: $0, toOffset: $1) }
                }
                #endif
                if !hidden[.plan] { Section("Plan across cities") {
                    HStack {
                        Slider(value: $plan, in: -48...48, step: 1).accessibilityLabel("Plan across cities")
                        Text(plan == 0 ? "Now" : planText).monospacedDigit().frame(minWidth: 72, alignment: .trailing)
                    }
                    if plan != 0 { Button("Back to now") { plan = 0 } }
                } }
            }
            .readableColumn()
            .onChange(of: hidden[.plan]) { plan = 0 }
            .barTitle("World Clock")
            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                #endif
                // Two groups on the glass, like Apple's apps: the views, then the one action.
                ToolbarItemGroup(placement: .primaryAction) {
                    if !hidden[.nightstand] { Button { stand = true } label: { Label("Nightstand", systemImage: "moon") } }
                    Button { settings = true } label: { Label("Settings", systemImage: "gearshape") }
                }
                ToolbarSpacer(.fixed, placement: .primaryAction)
                ToolbarItem(placement: .primaryAction) { Button { adding = true } label: { Label("Add City", systemImage: "plus") } }
            }
            .sheet(isPresented: $adding) { AddCity() }
            .sheet(item: $detail) { CityDetail(city: $0) }
            #if os(iOS)
            .fullScreenCover(isPresented: $stand) { Nightstand() }
            #else
            .sheet(isPresented: $stand) { Nightstand().frame(minWidth: 600, minHeight: 400) }
            #endif
        }
    }

    private var planText: String {
        let m = Int(abs(plan)) * 15
        return "\(plan > 0 ? "+" : "-")\(m / 60):\(String(format: "%02d", m % 60))"
    }
}

struct CityRow: View {
    let city: City
    let at: Date
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Clockwork.offsetLabel(zone: city.zone, at: at)).face(.footnote).foregroundStyle(.secondary)
                Text(city.name).face(.title3)
            }
            Spacer()
            if let day = Cities.isDay(city, at: at) {
                Image(systemName: day ? "sun.max" : "moon").foregroundStyle(.secondary).accessibilityLabel(day ? "Day" : "Night")
            }
            TimeText(date: at, zone: TimeZone(identifier: city.zone) ?? .current)
        }
        .contentShape(Rectangle())
    }
}

/// A one-colour world map: land in grey, night shaded along the real line, your cities pinned with their time.
struct WorldMap: View {
    let zones: [City]
    let at: Date
    let pin: Color
    private static let north = 84.0, south = -58.0   // nobody has a clock past these
    /// Coastlines from scripts/gen_land.py, in degrees right of the date line and down from `north`.
    private static let land: Path = {
        var p = Path()
        for r in Cities.land {
            p.addLines(stride(from: 0, to: r.count - 1, by: 2).map { CGPoint(x: r[$0] + 180, y: north - r[$0 + 1]) })
            p.closeSubpath()
        }
        return p
    }()
    var body: some View {
        Canvas { g, size in
            let k = size.width / 360
            func pt(_ lat: Double, _ lon: Double) -> CGPoint { CGPoint(x: (lon + 180) * k, y: (Self.north - lat) * k) }
            #if os(iOS)
            let card = Path(CGRect(origin: .zero, size: size))   // edge to edge
            #else
            let card = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 16)
            #endif
            g.clip(to: card); g.fill(card, with: .color(.secondary.opacity(0.08)))
            g.fill(Self.land.applying(.init(scaleX: k, y: k)), with: .color(.secondary.opacity(0.35)))
            let s = Clockwork.subsolar(at), edge = s.lat > 0 ? size.height : 0
            var night = Path(); night.move(to: CGPoint(x: 0, y: edge))
            for x in stride(from: 0.0, through: 360, by: 3) { night.addLine(to: pt(Clockwork.terminatorLat(s, lon: x - 180), x - 180)) }
            night.addLine(to: CGPoint(x: size.width, y: edge)); night.closeSubpath()
            g.fill(night, with: .color(.black.opacity(0.25)))
            let pins = zones.compactMap { z in Cities.coords[z.city].flatMap { $0.count == 2 ? (z, pt($0[0], $0[1])) : nil } }
            var taken = pins.map { CGRect(x: $0.1.x - 3, y: $0.1.y - 3, width: 6, height: 6) }
            for r in taken { g.fill(Path(ellipseIn: r), with: .color(pin)) }
            // Beside the pin, else under or over it, wherever it covers nothing. No room: the pin stands alone, the list has the time.
            for (z, c) in pins {
                let t = at.formatted(Date.FormatStyle(timeZone: TimeZone(identifier: z.zone) ?? .current).hour().minute())
                let label = g.resolve(Text(verbatim: "\(z.name) \(t)").font(.caption2.weight(.medium)).foregroundStyle(.primary))
                let s = label.measure(in: size)
                let spots = [CGPoint(x: c.x + 6, y: c.y - s.height / 2), CGPoint(x: c.x - 6 - s.width, y: c.y - s.height / 2),
                             CGPoint(x: c.x - s.width / 2, y: c.y + 5), CGPoint(x: c.x - s.width / 2, y: c.y - 5 - s.height)]
                guard let box = spots.map({ CGRect(origin: $0, size: s) }).first(where: { b in
                    CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 2).contains(b) && !taken.contains { $0.intersects(b) }
                }) else { continue }
                taken.append(box); g.draw(label, in: box)
            }
        }
        .aspectRatio(360 / (Self.north - Self.south), contentMode: .fit)
        .accessibilityElement().accessibilityLabel("World map with day and night")
    }
}

#if os(macOS)

/// One city in the Mac grid: a small face, the name, the offset. Right click to remove.
struct CityCard: View {
    @Environment(Store.self) private var store
    let city: City
    let shift: TimeInterval
    let open: () -> Void
    var body: some View {
        TimelineView(.everyMinute) { ctx in
            let at = ctx.date.addingTimeInterval(shift)
            Button(action: open) {
                VStack(spacing: 6) {
                    ClockFace(zone: TimeZone(identifier: city.zone) ?? .current, shift: shift, night: Cities.isDay(city, at: at).map { !$0 } ?? false)
                        .frame(width: 112).padding(.bottom, 4)
                    Text(city.name).face(.headline).lineLimit(1)
                    Text(Clockwork.offsetLabel(zone: city.zone, at: at)).face(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity).padding(12)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 16))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(city.name), \(Clockwork.offsetLabel(zone: city.zone, at: at))")
            .contextMenu { Button("Remove", role: .destructive) { store.zones.removeAll { $0.id == city.id } } }
        }
    }
}
#endif

struct AddCity: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var q = ""
    var body: some View {
        NavigationStack {
            List(Cities.byName.filter { q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) || $0.city.localizedCaseInsensitiveContains(q) }) { c in
                Button(c.name) {
                    if !store.zones.contains(where: { $0.city == c.city }) { store.zones.append(c) }
                    dismiss()
                }
            }
            .listStyle(.plain)
            .searchable(text: $q, prompt: "Search for a city")
            .barTitle("Choose a City")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

struct CityDetail: View {
    let city: City
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var nick = ""
    /// The live record, so the title follows the name as you type.
    private var current: City { store.zones.first { $0.id == city.id } ?? city }
    var body: some View {
        let tz = TimeZone(identifier: city.zone) ?? .current, now = Date.now
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let p = Cities.coords[city.city]
        let t = p.flatMap { Clockwork.sunTimes(on: now, lat: $0[0], lon: $0[1], cal: cal) }
        return NavigationStack {
            List {
                Section {
                    VStack(spacing: 6) {
                        TimeText(date: now, zone: tz, size: 52)
                        Text(Clockwork.offsetLabel(zone: city.zone, at: now)).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity).listRowBackground(Color.clear)
                }
                Section {
                    // Your own name for the city; empty goes back to the real one.
                    LabeledContent("Name") {
                        TextField("Name", text: $nick, prompt: Text(verbatim: city.realName))
                            .labelsHidden().multilineTextAlignment(.trailing).textFieldStyle(.plain)
                    }
                    .onChange(of: nick) {
                        guard let i = store.zones.firstIndex(where: { $0.id == city.id }) else { return }
                        let v = String(nick.trimmingCharacters(in: .whitespaces).prefix(40))
                        store.zones[i].nick = v.isEmpty ? nil : v
                    }
                }
                Section {
                    LabeledContent("Sunrise") { if let t { TimeText(date: t.rise, zone: tz, size: 17, weight: .regular) } else { Text("None today") } }
                    LabeledContent("Sunset") { if let t { TimeText(date: t.set, zone: tz, size: 17, weight: .regular) } else { Text("None today") } }
                    LabeledContent("Daylight", value: t.map { Clockwork.durationText($0.set.timeIntervalSince($0.rise)).replacingOccurrences(of: #" \d+ sec"#, with: "", options: .regularExpression) } ?? "None today")
                    if let s = Clockwork.nextShift(zone: city.zone, after: now) {
                        // Read on the wall clock as it turns ("Sun, Nov 1, 2:00 AM").
                        LabeledContent(s.to > s.from ? LocalizedStringKey("Clocks go forward") : "Clocks go back", value: s.at.formatted(Date.FormatStyle(timeZone: TimeZone(secondsFromGMT: s.from) ?? tz).weekday(.abbreviated).month(.abbreviated).day().hour().minute()))
                    }
                }
            }
            .listStyle(.plain)
            .barTitle(verbatim: current.name)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear { nick = city.nick ?? "" }
        }
    }
}
