import ArchwayCore
import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// The verse as a picture for the Lock Screen. The clock has the top third to itself.
struct WallpaperCard: View {
    let content: VerseContent
    let size: CGSize

    var body: some View {
        let c = ArchColors.of(content.style), w = min(size.width, size.height * 0.56), step = w * 0.045, opening = w * 0.74, top = size.height * 0.3
        ZStack(alignment: .top) {
            Arches(style: content.style, top: top, step: step, opening: opening, photo: OwnPhoto.image(content.photo, .screen))
            VStack(spacing: w * 0.03) {
                VerseInDoor(text: content.full, opening: opening, height: size.height * 0.36, margin: w * 0.07, sizes: w * 0.035...w * 0.066, ink: c.ink)
                Text(content.verse.ref).font(.custom("Figtree-SemiBold", fixedSize: w * 0.04)).foregroundStyle(c.accent)
            }
            .padding(.top, top + step * 3 + w * 0.03)
        }
        .frame(width: size.width, height: size.height)
    }
}

struct WallpaperPicture: Transferable {
    let png: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }.suggestedFileName("Wallpaper.png")
    }

    @MainActor init?(_ content: VerseContent, size: CGSize, scale: CGFloat) {
        let renderer = ImageRenderer(content: WallpaperCard(content: content, size: size))
        renderer.scale = scale
        renderer.isOpaque = true
        guard let data = renderer.uiImage?.pngData() else { return nil }
        png = data
    }
}

struct WallpaperView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var scale
    let verse: Verse
    @State private var picture: WallpaperPicture?

    /// The size of this iPhone's screen, held upright.
    @MainActor private static var screen: CGSize {
        let size = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen.bounds.size }.first ?? CGSize(width: 402, height: 874)
        return CGSize(width: min(size.width, size.height), height: max(size.width, size.height))
    }

    var body: some View {
        // Asked again each time, because Plus can end while this page is open.
        let content = model.content(of: verse), screen = Self.screen, shrink = 400 / screen.height
        NavigationStack {
            Page(title: "Wallpaper") {
                WallpaperCard(content: content, size: screen)
                    .scaleEffect(shrink).frame(width: screen.width * shrink, height: 400)
                    .clipShape(.rect(cornerRadius: 28))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Picture of the verse. \(verse.ref)")
                Note("Choose Save Image. Then open the picture in Photos, tap Share and Use as Wallpaper.")
            } footer: {
                if let picture {
                    ShareLink(item: picture, preview: SharePreview(verse.ref, image: Image(uiImage: UIImage(data: picture.png) ?? UIImage()))) { Text("Save wallpaper") }
                        .buttonStyle(MainButton())
                        .simultaneousGesture(TapGesture().onEnded { model.didFinishSomething() })
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly).tint(Look.ink)
                }
            }
        }
        .task(id: content) { picture = nil; picture = WallpaperPicture(content, size: screen, scale: scale) }
    }
}
