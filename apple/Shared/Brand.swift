import SwiftUI
#if os(iOS)
import AlarmKit

/// What an alarm carries into the system alert and the Live Activity.
struct TocksAlarm: AlarmMetadata { var label = "" }
#endif

/// Accent colours to pick in Settings, each lighter in dark mode, or any colour by its hex. Kept in the app group so the Lock Screen timer matches.
enum Accent: RawRepresentable, Hashable {
    case blue, bright, teal, green, pink, graphite, custom(Int)
    static let order: [Accent] = [.blue, .bright, .teal, .green, .pink, .graphite]
    static let defaults = UserDefaults(suiteName: Store.group) ?? .standard
    static var current: Accent { defaults.string(forKey: "accent").flatMap(Accent.init) ?? .blue }
    init?(rawValue: String) {
        if let p = Self.order.first(where: { $0.rawValue == rawValue }) { self = p; return }
        let h = rawValue.hasPrefix("#") ? String(rawValue.dropFirst()) : rawValue
        guard h.count == 6, h.allSatisfy(\.isHexDigit), let n = Int(h, radix: 16) else { return nil }
        self = .custom(n)
    }
    var rawValue: String {   // spelled out: == on a RawRepresentable reads rawValue, so comparing in here never ends
        switch self {
        case .blue: "blue"
        case .bright: "bright"
        case .teal: "teal"
        case .green: "green"
        case .pink: "pink"
        case .graphite: "graphite"
        case .custom(let n): String(format: "#%06X", n)
        }
    }
    private static func light(_ n: Int) -> Double { (0.2126 * Double(n >> 16 & 255) + 0.7152 * Double(n >> 8 & 255) + 0.0722 * Double(n & 255)) / 255 }
    /// Text on top of the accent.
    var ink: Color {
        guard case .custom(let n) = self else { return Color(light: .white, dark: .black) }
        let l = Self.light(n)
        return Color(light: l > 0.55 ? .black : .white, dark: l > 0.55 || l < 0.15 ? .black : .white)
    }
    var name: LocalizedStringKey {
        switch self {
        case .blue: "Blue"
        case .bright: "Bright Blue"
        case .teal: "Teal"
        case .green: "Green"
        case .pink: "Pink"
        case .graphite: "Graphite"
        case .custom: "Custom"
        }
    }
    var color: Color {
        switch self {
        case .blue: Color(light: .init(hex: 0x0a5fd6), dark: .init(hex: 0x4da3ff))   // the brand blue, as in the web tokens
        case .bright: Color(light: .init(hex: 0x007aff), dark: .init(hex: 0x3d9bff))
        case .teal: Color(light: .init(hex: 0x087e8b), dark: .init(hex: 0x40c8d8))
        case .green: Color(light: .init(hex: 0x1a7f37), dark: .init(hex: 0x34d058))
        case .pink: Color(light: .init(hex: 0xd6246e), dark: .init(hex: 0xff6fa8))
        case .graphite: Color(light: .init(hex: 0x48484a), dark: .init(hex: 0xc7c7cc))
        // Exactly the colour picked, unless the page would swallow it: near white on white, near black on black.
        case .custom(let n): Color(light: Self.light(n) > 0.85 ? Color(hex: n).mix(with: .black, by: 0.4) : Color(hex: n), dark: Self.light(n) < 0.15 ? Color(hex: n).mix(with: .white, by: 0.6) : Color(hex: n))
        }
    }
}

extension Color {
    /// The accent picked in Settings; the brand blue until then.
    static var tocks: Color { Accent.current.color }
    init(hex: Int) { self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    init(light: Color, dark: Color) {
        #if os(watchOS)
        self = dark   // the watch is always dark
        #elseif os(macOS)
        self.init(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .vibrantDark]) != nil ? NSColor(dark) : NSColor(light) })
        #else
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
        #endif
    }
}


/// Parts of the app that Settings can hide. Alarms always stay.
enum Feature: String, CaseIterable {
    case world, stopwatch, timers, nightstand, plan, sleep, sounds, check, intervals, speak, recents, routines, countdowns
    var name: LocalizedStringKey {
        switch self {
        case .world: "World Clock"
        case .stopwatch: "Stopwatch"
        case .timers: "Timers"
        case .nightstand: "Nightstand"
        case .plan: "Plan across cities"
        case .sleep: "Sleep | Wake Up"
        case .sounds: "Sleep Sounds"
        case .check: "Wake Up Check"
        case .intervals: "Intervals"
        case .speak: "Speak"
        case .recents: "Recents"
        case .routines: "Routines"
        case .countdowns: "Countdowns"
        }
    }
}

/// What is hidden, as one setting: `@AppStorage("hidden") var hidden = Hidden()`, then `hidden[.sleep]`.
struct Hidden: RawRepresentable, Equatable {
    var rawValue = ""
    subscript(_ f: Feature) -> Bool {
        get { rawValue.split(separator: ",").contains { $0 == f.rawValue } }
        set { rawValue = Feature.allCases.filter { $0 == f ? newValue : self[$0] }.map(\.rawValue).joined(separator: ",") }
    }
}

/// The typeface from Settings: Apple's San Francisco, or Helvetica Neue a step thinner than regular, as on iOS 7. Both ship with the system.
enum Face: String {
    case system, helvetica
    #if os(macOS)
    private static let sizes: [Font.TextStyle: CGFloat] = [.title: 22, .title2: 17, .title3: 15, .headline: 13, .body: 13, .subheadline: 11, .footnote: 10, .caption: 10]
    #else
    private static let sizes: [Font.TextStyle: CGFloat] = [.title: 28, .title2: 22, .title3: 20, .headline: 17, .body: 17, .subheadline: 15, .footnote: 13, .caption: 12]
    #endif
    func font(_ style: Font.TextStyle, _ weight: Font.Weight?) -> Font {
        self == .system ? .system(style, weight: weight) : .custom(style == .headline ? "HelveticaNeue-Medium" : "HelveticaNeue-Light", size: Self.sizes[style] ?? 17, relativeTo: style)
    }
    func font(size: CGFloat, _ weight: Font.Weight) -> Font {
        self == .system ? .system(size: size, weight: weight) : .custom(weight == .ultraLight || weight == .thin ? "HelveticaNeue-Thin" : weight == .medium ? "HelveticaNeue-Medium" : "HelveticaNeue-Light", fixedSize: size)
    }
}

private struct FaceStyle: ViewModifier {
    @AppStorage("face") private var face: Face = .system
    let style: Font.TextStyle, size: CGFloat?, weight: Font.Weight?
    func body(content: Content) -> some View { content.font(size.map { face.font(size: $0, weight ?? .regular) } ?? face.font(style, weight)) }
}

private struct BarTitle: ViewModifier {
    let title: Text
    func body(content: Content) -> some View {
        content.navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { title.face(.headline).lineLimit(1).accessibilityAddTraits(.isHeader) } }
            #endif
    }
}

/// A settings-like page: a flat white list on iPhone, a form on the Mac.
struct Page<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        #if os(iOS)
        List { content }.listStyle(.plain)
        #else
        Form { content }
        #endif
    }
}

extension View {
    func face(_ style: Font.TextStyle, _ weight: Font.Weight? = nil) -> some View { modifier(FaceStyle(style: style, size: nil, weight: weight)) }
    func face(size: CGFloat, _ weight: Font.Weight = .regular) -> some View { modifier(FaceStyle(style: .body, size: size, weight: weight)) }

    /// A heading stays at the top while its rows scroll by. Filled in, so the rows do not show through its words.
    func solidHeader() -> some View {
        #if os(iOS)
        frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4).background(Color(.systemBackground)).padding(.vertical, -4)
        #else
        self
        #endif
    }

    /// The page's name, small and in the top bar with the buttons.
    func barTitle(_ key: LocalizedStringKey) -> some View { modifier(BarTitle(title: Text(key))) }
    func barTitle(verbatim s: String) -> some View { modifier(BarTitle(title: Text(verbatim: s))) }

    /// iPhone: edge to edge on plain white, no boxes. Mac windows can be very wide, so lists stay in a readable column like macOS Clock.
    func readableColumn() -> some View {
        #if os(iOS)
        listStyle(.plain)
        #elseif os(macOS)
        frame(maxWidth: 640).frame(maxWidth: .infinity)
        #else
        self
        #endif
    }
}
