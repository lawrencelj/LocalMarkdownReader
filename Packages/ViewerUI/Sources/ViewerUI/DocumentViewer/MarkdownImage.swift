import SwiftUI

extension EnvironmentValues {
    @Entry var markdownImageDocument: URL?
}

#if os(macOS)
import ImageIO
import UniformTypeIdentifiers

/// Never fetch remote content or allow a document to preview files outside its folder.
struct MarkdownImage: View {
    let source: String
    let alt: String
    let document: URL?
    @State private var thumbnail: CGImage?

    var body: some View {
        Group {
            if let thumbnail {
                Image(decorative: thumbnail, scale: 1)
                    .resizable().scaledToFit()
                    .frame(maxWidth: CGFloat(thumbnail.width), maxHeight: 480)
                    .accessibilityElement().accessibilityLabel(alt)
            } else {
                Label(alt, systemImage: "photo").foregroundStyle(.secondary)
            }
        }
        .task(id: source) {
            thumbnail = nil
            guard let document else { return }
            let image = await Task.detached(priority: .utility) { [source] in
                Self.load(source, relativeTo: document)
            }.value
            if !Task.isCancelled { thumbnail = image }
        }
    }

    nonisolated static func load(_ source: String, relativeTo document: URL) -> CGImage? {
        guard document.isFileURL, let path = source.removingPercentEncoding,
              !path.hasPrefix("/"), !path.contains(":"), !path.contains("\0"),
              !path.split(separator: "/").contains("..") else { return nil }
        let directory = document.deletingLastPathComponent().resolvingSymlinksInPath()
        let file = directory.appendingPathComponent(path).resolvingSymlinksInPath()
        guard file.pathComponents.starts(with: directory.pathComponents),
              ["png", "jpg", "jpeg", "gif", "webp", "heic"].contains(file.pathExtension.lowercased()),
              let info = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              info.isRegularFile == true, let size = info.fileSize, size <= 16 * 1024 * 1024,
              let image = CGImageSourceCreateWithURL(file as CFURL, nil),
              let type = CGImageSourceGetType(image),
              [UTType.png, .jpeg, .gif, .webP, .heic].contains(where: { $0.identifier == type as String })
        else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(image, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1600
        ] as CFDictionary)
    }
}
#endif
