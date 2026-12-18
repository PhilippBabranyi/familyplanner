import UIKit

/// Makes a photo small enough to send: the AI reads a letter fine at 1600 points, and a camera photo of 12 megapixels
/// would be many megabytes.
enum PhotoPreparation {
    static let maxSide: CGFloat = 1600
    static let quality: CGFloat = 0.7

    /// The picture as JPEG, scaled down so that its longer side is at most `maxSide`. Nil if there is no picture.
    static func jpeg(from image: UIImage?, maxSide: CGFloat = PhotoPreparation.maxSide) -> Data? {
        guard let image, image.size.width > 0, image.size.height > 0 else { return nil }
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, maxSide / longest)
        let target = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let scaled = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return scaled.jpegData(compressionQuality: quality)
    }

    /// The same for the bytes of a picture from the photo library (any format the system can read).
    static func jpeg(fromData data: Data?, maxSide: CGFloat = PhotoPreparation.maxSide) -> Data? {
        guard let data else { return nil }
        return jpeg(from: UIImage(data: data), maxSide: maxSide)
    }
}
