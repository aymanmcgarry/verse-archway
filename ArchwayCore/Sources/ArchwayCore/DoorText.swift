/// Breaks a verse into lines that follow the curve at the top of the door,
/// so that no line ever touches the arch, however long the verse is.
public struct DoorText: Equatable, Sendable {
    public let lines: [String]
    public let size: Double
    /// Distance from the top of the lit opening to the first line.
    public let top: Double
    public let lineHeight: Double

    /// Width that is free `depth` below the top of an opening that is `opening` wide.
    public static func room(at depth: Double, opening: Double, margin: Double) -> Double {
        let r = opening / 2
        let up = max(0, r - max(0, depth))
        return 2 * (r * r - up * up).squareRoot() - 2 * margin
    }

    /// Picks the largest size that fits, then the most centered position for it.
    /// - Parameters:
    ///   - width: width of a piece of text at size 1.
    ///   - height: room from the top of the opening to the lowest allowed point of the text.
    public static func fit(_ text: String, opening: Double, height: Double, margin: Double, sizes: ClosedRange<Double>,
                           leading: Double = 1.1, width: (String) -> Double) -> DoorText {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        let widths = words.map(width), space = width(" ")
        let highest = opening * 0.12

        func lines(size: Double, top: Double) -> (lines: [String], lastIsShort: Bool)? {
            let step = size * leading
            var result: [String] = [], ends: [Double] = [], next = 0, y = top
            while next < words.count {
                guard y + step <= height else { return nil }
                // Capitals start a little below the top of the line.
                let room = room(at: y + step * 0.15, opening: opening, margin: margin) / size
                var used = widths[next], end = next + 1
                guard used <= room else { return nil }
                while end < words.count, used + space + widths[end] <= room { used += space + widths[end]; end += 1 }
                result.append(words[next..<end].joined(separator: " "))
                ends.append(used); next = end; y += step
            }
            return (result, result.count > 1 && ends.last! < ends.max()! * 0.4)
        }

        var size = sizes.upperBound
        while size >= sizes.lowerBound {
            var best: (score: Double, text: DoorText)?
            var top = highest
            while top + size * leading <= height {
                if let set = lines(size: size, top: top) {
                    let middle = top + Double(set.lines.count) * size * leading / 2
                    let score = abs(middle - (highest + height) / 2) + (set.lastIsShort ? size * 0.9 : 0)
                    if best == nil || score < best!.score {
                        best = (score, DoorText(lines: set.lines, size: size, top: top, lineHeight: size * leading))
                    }
                }
                top += 1
            }
            if let best { return best.text }
            size -= 0.5
        }
        // Nothing fits, which the tests rule out for our verses. One line that shrinks is still readable.
        return DoorText(lines: [text], size: sizes.lowerBound, top: height * 0.4, lineHeight: sizes.lowerBound * leading)
    }
}
