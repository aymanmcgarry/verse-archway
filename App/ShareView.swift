import ArchwayCore
import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// The square picture that is sent.
struct ShareCard: View {
    let content: VerseContent

    var body: some View {
        let c = ArchColors.of(content.style)
        ZStack(alignment: .top) {
            Arches(style: content.style, top: 14, step: 16, opening: 248)
            VStack(spacing: 10) {
                Text(content.full.count <= 130 ? content.full : content.short)
                    .font(.custom("Newsreader-Medium", fixedSize: 27)).minimumScaleFactor(0.5).foregroundStyle(c.ink)
                Text(content.verse.ref).font(.custom("Figtree-SemiBold", fixedSize: 16)).foregroundStyle(c.accent)
                Text("Verse Archway").font(.custom("Figtree-SemiBold", fixedSize: 12.5)).foregroundStyle(c.ink.opacity(0.75)).padding(.top, 6)
            }
            .multilineTextAlignment(.center)
            .frame(width: 202, height: 238)
            .padding(.top, 104)
        }
        .frame(width: 360, height: 360)
    }
}

struct VersePicture: Transferable {
    let png: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }.suggestedFileName("Verse.png")
    }

    @MainActor init?(_ content: VerseContent) {
        let renderer = ImageRenderer(content: ShareCard(content: content))
        renderer.scale = 3
        renderer.isOpaque = true
        guard let data = renderer.uiImage?.pngData() else { return nil }
        png = data
    }
}

struct ShareView: View {
    @Environment(\.dismiss) private var dismiss
    let content: VerseContent
    @State private var picture: VersePicture?
    @State private var copied = false

    var body: some View {
        NavigationStack {
            Page(title: "Share") {
                ShareCard(content: content)
                    .scaleEffect(310 / 360).frame(width: 310, height: 310)
                    .clipShape(.rect(cornerRadius: 18))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Picture of the verse. \(content.verse.ref)")
                Note("Sends this picture, with the app’s name in small print.")
            } footer: {
                if let picture {
                    ShareLink(item: picture, preview: SharePreview(content.verse.ref, image: Image(uiImage: UIImage(data: picture.png) ?? UIImage()))) { Text("Share picture") }
                        .buttonStyle(MainButton())
                }
                Button(copied ? "Copied" : "Copy the words") {
                    UIPasteboard.general.string = "\(content.full)\n\(content.verse.ref) (\(content.bible.name))"
                    copied = true
                }
                .buttonStyle(QuietButton())
                .sensoryFeedback(.success, trigger: copied)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly).tint(Look.ink)
                }
            }
        }
        .task { picture = VersePicture(content) }
    }
}
