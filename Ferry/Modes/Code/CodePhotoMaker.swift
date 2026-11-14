import SwiftUI
import UIKit
import ImageIO
import FerryKit

/// A photo waiting in the composer: the JPEG that will go to the Mac and a small picture to show.
struct CodeDraftPhoto: Identifiable, Equatable {
    let id: String
    let jpeg: Data
    let thumb: UIImage
    let pixels: CGSize
}

/// Makes a picture from the library or the camera ready for a Code reply (lane threads, spike S14): drawn again at
/// most `CodePhoto.maxLongEdge` pixels on the long edge, upright, as a JPEG with no location or camera metadata (only
/// the pixels are drawn again), compressed until its command fits one frame.
enum CodePhotoMaker {
    static func make(_ data: Data, for ref: CodeSessionRef) -> CodeDraftPhoto? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let id = UUID().uuidString
        for edge in [CodePhoto.maxLongEdge, 1280, 1024, 800] {
            guard let image = scaled(src, edge: edge) else { return nil }
            let ui = UIImage(cgImage: image)
            for q in [0.82, 0.7, 0.6, 0.5, 0.4] as [CGFloat] {
                guard let jpeg = ui.jpegData(compressionQuality: q), jpeg.count <= CodePhoto.maxBytes else { continue }
                guard CodePhoto(session: ref, id: id, jpeg: jpeg).fitsOneFrame else { continue }
                let thumb = scaled(src, edge: 240).map(UIImage.init(cgImage:)) ?? ui
                return CodeDraftPhoto(id: id, jpeg: jpeg, thumb: thumb, pixels: CGSize(width: image.width, height: image.height))
            }
        }
        return nil
    }

    /// From the camera: its picture as a JPEG first, so the same path turns it upright and drops its metadata.
    static func make(_ image: UIImage, for ref: CodeSessionRef) -> CodeDraftPhoto? {
        guard let data = image.jpegData(compressionQuality: 0.95) else { return nil }
        return make(data, for: ref)
    }

    private static func scaled(_ src: CGImageSource, edge: Int) -> CGImage? {
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceShouldCacheImmediately: true,
                                     kCGImageSourceThumbnailMaxPixelSize: edge]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }
}

/// The system camera (`UIImagePickerController` with `.camera`): Apple's own control for taking a photo, which SwiftUI
/// does not offer by itself. Shown full screen; hands back the photo or nothing.
struct CodeCamera: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    static var available: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .camera
        p.cameraCaptureMode = .photo
        p.delegate = context.coordinator
        return p
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    @MainActor final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void
        init(done: @escaping (UIImage?) -> Void) { self.done = done }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
