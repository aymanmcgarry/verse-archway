import ArchwayCore
import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// The square picture that is sent.
struct ShareCard: View {
    static let opening: CGFloat = 248, textHeight: CGFloat = 228, margin: CGFloat = 16, sizes: ClosedRange<CGFloat> = 15...27
    let content: VerseContent

    var body: some View {
        let c = ArchColors.of(content.style)
        ZStack(alignment: .top) {
            Arches(style: content.style, top: 14, step: 16, opening: Self.opening, photo: OwnPhoto.image(content.photo, .widget))
            VStack(spacing: 8) {
                VerseInDoor(text: content.full, opening: Self.opening, height: Self.textHeight, margin: Self.margin, sizes: Self.sizes, ink: c.ink)
                Text(content.verse.ref).font(.custom("Figtree-SemiBold", fixedSize: 16)).foregroundStyle(c.accent)
                Text("Verse Archway").font(.custom("Figtree-SemiBold", fixedSize: 12.5)).foregroundStyle(c.ink.opacity(0.75)).padding(.top, 2)
            }
            .padding(.top, 62)
        }
        .frame(width: 360, height: 360)
    }
}

struct VersePicture: Transferable {
    let content: VerseContent
    let png: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }.suggestedFileName("Verse.png")
    }

    @MainActor init?(_ content: VerseContent) {
        let renderer = ImageRenderer(content: ShareCard(content: content))
        renderer.scale = 3
        renderer.isOpaque = true
        guard let data = renderer.uiImage?.pngData() else { return nil }
        self.content = content
        png = data
    }
}

struct ShareView: View {
    @Environment(AppModel.self) private var model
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
                if let picture, picture.content == content {
                    ShareLink(item: picture, preview: SharePreview(content.verse.ref, image: Image(uiImage: UIImage(data: picture.png) ?? UIImage()))) { Text("Share picture") }
                        .buttonStyle(MainButton())
                        .simultaneousGesture(TapGesture().onEnded { model.didFinishSomething() })
                }
                Button(copied ? "Copied" : "Copy the words") {
                    UIPasteboard.general.string = "\(content.full)\n\(content.verse.ref) (\(content.bible.name))"
                    copied = true
                    model.didFinishSomething()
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
        // Plus can end or a new day can begin while this page is open. The picture that is sent must be the one shown.
        .task(id: content) { picture = VersePicture(content) }
    }
}
