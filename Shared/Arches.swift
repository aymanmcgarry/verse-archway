import ArchwayCore
import SwiftUI

/// A round-topped door that runs off the bottom edge.
struct Arch: Shape {
    let width: CGFloat
    let top: CGFloat
    let centerX: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = width / 2, bottom = rect.maxY + 60
        var p = Path()
        p.move(to: CGPoint(x: centerX - r, y: bottom))
        p.addLine(to: CGPoint(x: centerX - r, y: top + r))
        p.addArc(center: CGPoint(x: centerX, y: top + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: centerX + r, y: bottom))
        p.closeSubpath()
        return p
    }
}

/// The nested arches with light in the opening. This is the app's whole look.
struct Arches: View {
    let style: ArchStyle
    /// Top of the outermost arch.
    let top: CGFloat
    /// Thickness of each arch.
    let step: CGFloat
    /// Width of the lit opening.
    let opening: CGFloat
    /// `nil` centers the door.
    var centerX: CGFloat?
    /// The user's own photo in place of the walls. Only the door stands in front of it, and the photo shows through its light.
    var photo: UIImage?
    /// True where white words stand on the wall itself.
    var wordsOnWall = false
    /// How much of the door's light covers a photo. Words stay readable on it even over black (ContrastTests).
    static let lightOverPhoto = 0.85

    var body: some View {
        let c = ArchColors.of(style)
        GeometryReader { g in
            let x = centerX ?? g.size.width / 2
            ZStack {
                c.walls[0]
                if let photo {
                    Image(uiImage: photo).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                    LinearGradient(colors: wordsOnWall ? [c.walls[0].opacity(0.86), c.walls[0].opacity(0.72), c.walls[0].opacity(0.1)] : [c.walls[0].opacity(0.4), c.walls[0].opacity(0)],
                                   startPoint: wordsOnWall ? .leading : .top, endPoint: wordsOnWall ? .trailing : .bottom)
                }
                if photo != nil {
                    let door = Arch(width: opening, top: top + step * 3, centerX: x)
                    door.fill(c.lightTop.opacity(Self.lightOverPhoto))
                    door.stroke(c.walls[2], lineWidth: step * 0.7)
                } else {
                    ForEach(0..<3, id: \.self) { i in
                        Arch(width: opening + 2 * step * CGFloat(3 - i), top: top + step * CGFloat(i), centerX: x)
                            .fill(c.walls[i + 1].shadow(.inner(color: Color(hex: 0x12053A).opacity(0.5), radius: step * 0.55, x: step * 0.22, y: step * 0.5)))
                    }
                    Arch(width: opening, top: top + step * 3, centerX: x)
                        .fill(LinearGradient(colors: [c.lightTop, c.lightBottom], startPoint: .top, endPoint: .bottom)
                            .shadow(.inner(color: Color(hex: 0x12053A).opacity(0.26), radius: step * 0.55, x: step * 0.22, y: step * 0.5)))
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// One small door, used on the Plus page.
struct Door: View {
    let style: ArchStyle

    var body: some View {
        GeometryReader { g in
            Arches(style: style, top: 0, step: g.size.width * 0.085, opening: g.size.width * 0.49)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: g.size.width / 2, topTrailingRadius: g.size.width / 2))
        }
        .accessibilityHidden(true)
    }
}
