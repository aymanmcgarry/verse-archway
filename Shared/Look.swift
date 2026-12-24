import ArchwayCore
import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

enum Look {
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
        case .lagoon: .init([0x063B63, 0x07598A, 0x0579AD, 0x0AA0CC, 0x4CCBE6, 0xFFFFFF, 0xD3F3FF, 0x04304F, 0x065F91])
        case .garnet: .init([0x2E0413, 0x520A20, 0x7C1030, 0xA81D42, 0xD6455F, 0xFFF6EE, 0xFFCFC2, 0x3A0716, 0x8A1434])
        case .daybreak: .init([0x3A1A78, 0x7A2494, 0xC23A8C, 0xF26A6A, 0xFFB45C, 0xFFFFFF, 0xFFF0C2, 0x33155F, 0x8A2A86])
        case .meadow: .init([0x17400C, 0x28610F, 0x438413, 0x6BA81F, 0xA6CF3C, 0xFFFFFF, 0xF3F7B8, 0x16360C, 0x376D10])
        case .iris: .init([0x35205F, 0x523489, 0x7450B4, 0x9A78D8, 0xC6AEF2, 0xFFFFFF, 0xEBE0FF, 0x2B1950, 0x63409F])
        case .summer: .init([0x00566B, 0x00808A, 0x12AB9D, 0xFFC23D, 0xFF8A3C, 0xFFFFFF, 0xFFE9C9, 0x04394A, 0x00656F])
        }
    }
}

extension Font {
    /// Newsreader, for verses and titles.
    static func verse(_ size: CGFloat, bold: Bool = false, relativeTo style: TextStyle = .body) -> Font {
        .custom(bold ? "Newsreader-SemiBold" : "Newsreader-Medium", size: size, relativeTo: style)
    }

    /// Figtree, for everything else.
    static func ui(_ size: CGFloat, _ weight: Weight = .medium, relativeTo style: TextStyle = .body) -> Font {
        let name = switch weight { case .bold: "Figtree-Bold"; case .semibold: "Figtree-SemiBold"; default: "Figtree-Medium" }
        return .custom(name, size: size, relativeTo: style)
    }
}
