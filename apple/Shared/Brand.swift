import SwiftUI
#if os(iOS)
import AlarmKit

/// What an alarm carries into the system alert and the Live Activity.
struct TocksAlarm: AlarmMetadata { var label = "" }
#endif

/// Accent colours to pick in Settings, each lighter in dark mode. Kept in the app group so the Lock Screen timer matches.
enum Accent: String, CaseIterable {
    case blue, bright, teal, green, pink, graphite
    static let defaults = UserDefaults(suiteName: Store.group) ?? .standard
    static var current: Accent { defaults.string(forKey: "accent").flatMap(Accent.init) ?? .blue }
    var name: LocalizedStringKey {
        switch self {
        case .blue: "Blue"
        case .bright: "Bright Blue"
        case .teal: "Teal"
        case .green: "Green"
        case .pink: "Pink"
        case .graphite: "Graphite"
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


extension View {
    /// Mac windows can be very wide; keep lists in a readable column like macOS Clock. No effect on iPhone.
    func readableColumn() -> some View {
        #if os(macOS)
        frame(maxWidth: 640).frame(maxWidth: .infinity)
        #else
        self
        #endif
    }
}
