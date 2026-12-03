import UIKit
import Vision
import CoreImage

/// Cuts an object out of its photo, like long-pressing a subject in the Photos app.
///
/// Uses Apple's Vision framework (`VNGenerateForegroundInstanceMaskRequest`, iOS 17+), which runs
/// on-device. Returns nil when no subject is found or on devices/simulators that can't run the
/// request; the app then keeps the regular photo.
enum SubjectLifter {
    /// Photos are scaled down first so lifting stays fast.
    private static let maxSide: CGFloat = 1600
    private static let context = CIContext()

    static func cutout(from image: UIImage) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            lift(image)
        }.value
    }

    private static func lift(_ original: UIImage) -> UIImage? {
        // Redraw upright and smaller so the mask lines up with what the user sees.
        guard let upright = normalized(original), let cgImage = upright.cgImage else { return nil }

        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up)
        do {
            try handler.perform([request])
            guard let observation = request.results?.first,
                  !observation.allInstances.isEmpty else { return nil }
            let buffer = try observation.generateMaskedImage(
                ofInstances: observation.allInstances,
                from: handler,
                croppedToInstancesExtent: true
            )
            let ciImage = CIImage(cvPixelBuffer: buffer)
            guard let output = context.createCGImage(ciImage, from: ciImage.extent) else { return nil }
            return UIImage(cgImage: output)
        } catch {
            print("Subject lift failed: \(error)")
            return nil
        }
    }

    private static func normalized(_ image: UIImage) -> UIImage? {
        let longest = max(image.size.width, image.size.height)
        guard longest > 0 else { return nil }
        let scale = min(1, maxSide / longest)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
