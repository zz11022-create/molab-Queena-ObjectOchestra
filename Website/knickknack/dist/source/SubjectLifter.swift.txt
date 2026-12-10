import UIKit
import Vision
import CoreImage

/// 把物品从照片里抠出来，就像在相册里长按主体那样。
///
/// 使用苹果的 Vision 框架（`VNGenerateForegroundInstanceMaskRequest`，iOS 17+），在手机
/// 本地运行。找不到主体，或者设备/模拟器不支持这个请求时返回 nil；
/// 这时 App 会继续用原来的照片。
enum SubjectLifter {
    /// 照片先缩小，抠图才会快。
    private static let maxSide: CGFloat = 1600
    private static let context = CIContext()

    static func cutout(from image: UIImage) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            lift(image)
        }.value
    }

    private static func lift(_ original: UIImage) -> UIImage? {
        // 重新画成正向、缩小的图，让遮罩和用户看到的画面对齐。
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
