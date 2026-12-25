import ArchwayCore
import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

enum Look {
    /// True only in a build that holds the Arabic texts.
    static let isArabic = Bundle.main.preferredLocalizations.first == "ar"

    /// Newsreader has no Arabic letters. Amiri is drawn for Arabic books and for vowel marks.
    /// English verses keep Newsreader, also in an Arabic app: Amiri would spread their lines and cut them short.
    static func verseFont(bold: Bool, for bible: Bible? = nil) -> String {
        usesAmiri(bible) ? (bold ? "Amiri-Bold" : "Amiri-Regular") : (bold ? "Newsreader-SemiBold" : "Newsreader-Medium")
    }

    static func usesAmiri(_ bible: Bible?) -> Bool { isArabic && bible != .worldEnglish }

    static let page = Color(hex: 0xECE8FF)
    static let accent = Color(hex: 0x4A22E6)
    static let ink = Color(hex: 0x23104F)
    static let quiet = Color(hex: 0x4B3A80)
    static let line = Color(hex: 0xE4DFF6)
    static let gold = Color(hex: 0xFFD9A0)
}

struct ArchColors {
    /// Outer wall to the arch nearest the light.
    let walls: [Color]
    let lightTop: Color
    let lightBottom: Color
    let ink: Color
    let accent: Color

    private init(_ v: [UInt32]) {
        let c = v.map(Color.init(hex:))
        walls = Array(c[0...4]); lightTop = c[5]; lightBottom = c[6]; ink = c[7]; accent = c[8]
    }

    static func of(_ style: ArchStyle) -> ArchColors {
        switch style {
        case .cobalt: .init([0x2412C4, 0x3A1FE6, 0x5A2BFF, 0x8A35FF, 0xC23CF0, 0xFFFFFF, 0xFFE6D2, 0x23104F, 0x5A22D6])
        case .coral: .init([0xB30F3C, 0xD81A42, 0xF23440, 0xFF5A36, 0xFF8436, 0xFFFFFF, 0xFFEAB8, 0x4A0A1C, 0xB01238])
        case .olive: .init([0x003B3A, 0x00524B, 0x00705F, 0x009276, 0x1FB98A, 0xFFFFFF, 0xDEF4B4, 0x032F2C, 0x006A58])
        case .night: .init([0x070B33, 0x0F1960, 0x17268C, 0x1F36B8, 0x2A4BE6, 0xFFE9B8, 0xFF9F62, 0x1A1038, 0x6A1F10])
        case .rose: .init([0x5C0A4A, 0x86106A, 0xB01A86, 0xDC3AA0, 0xFF6CB4, 0xFFFFFF, 0xFFD6EA, 0x4A0838, 0xA0126C])
        case .gold: .init([0x7A3300, 0xA84A00, 0xD66A00, 0xF08C0A, 0xFFB52E, 0xFFFFFF, 0xFFF0B8, 0x4A2000, 0x8F4200])
        }
    }
}

extension Font {
    /// Newsreader, for verses and titles.
    static func verse(_ size: CGFloat, bold: Bool = false, relativeTo style: TextStyle = .body, for bible: Bible? = nil) -> Font {
        .custom(Look.verseFont(bold: bold, for: bible), size: size, relativeTo: style)
    }

    /// Figtree, for everything else.
    static func ui(_ size: CGFloat, _ weight: Weight = .medium, relativeTo style: TextStyle = .body) -> Font {
        let name = switch weight { case .bold: "Figtree-Bold"; case .semibold: "Figtree-SemiBold"; default: "Figtree-Medium" }
        return .custom(name, size: size, relativeTo: style)
    }
}

extension View {
    /// In an Arabic app the English verse still reads from left to right.
    @ViewBuilder func reads(_ bible: Bible) -> some View {
        if Look.isArabic, bible == .worldEnglish { environment(\.layoutDirection, .leftToRight) } else { self }
    }
}
