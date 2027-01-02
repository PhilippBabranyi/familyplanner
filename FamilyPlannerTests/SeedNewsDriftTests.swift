import SwiftUI
import UIKit
import XCTest
@testable import FamilyPlanner

/// "After the start '3 offen' stands still while the bubble 'Aufgaben' moves. Only after I look at another page and
/// come back does it stick to the bubble and move with it."
///
/// The number arrives when the seeds are drifting already. Two seeds start together here: the left one has its news
/// from the beginning, the right one gets it later. From then on both have to look the same at every moment.
@MainActor
final class SeedNewsDriftTests: XCTestCase {
    private final class LateNews: ObservableObject {
        @Published var text: String?
    }

    private struct TwoSeeds: View {
        @ObservedObject var late: LateNews

        var body: some View {
            HStack(spacing: 0) {
                seed(news: "3 offen")
                seed(news: late.text)
            }
            .background(Color.green)
            .ignoresSafeArea()
        }

        private func seed(news: String?) -> some View {
            SeedLink(title: "Aufgaben", news: news, identifier: "tasks", tilt: 26, driftDelay: 0, action: {})
                .frame(width: SeedNewsDriftTests.side, height: SeedNewsDriftTests.side)
        }
    }

    private static let side: CGFloat = 200

    func testNewsThatArriveLateMoveWithTheirSeed() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let late = LateNews()
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 2 * Self.side, height: Self.side)
        window.windowLevel = .alert + 1
        window.rootViewController = UIHostingController(rootView: TwoSeeds(late: late))
        window.isHidden = false
        defer { window.isHidden = true }

        try await Task.sleep(for: .milliseconds(700))
        late.text = "3 offen"
        var start: [UInt8] = []
        var moved = 0.0
        var apart = 0.0
        for _ in 0..<6 {
            try await Task.sleep(for: .milliseconds(400))
            let image = picture(of: window)
            let left = try half(of: image, at: 0)
            let right = try half(of: image, at: Int(Self.side))
            if start.isEmpty { start = left }
            moved = max(moved, difference(start, left, reach: 0))
            // The two may be drawn a fraction of a second apart, so that a point does not count.
            let now = max(difference(left, right, reach: 2), difference(right, left, reach: 2))
            guard now > apart else { continue }
            apart = now
            // Kept only if the test fails.
            let attachment = XCTAttachment(image: image)
            attachment.name = "seeds apart \(now)"
            add(attachment)
        }
        XCTAssertGreaterThan(moved, 0.02, "the seeds have to drift, otherwise this test proves nothing")
        // Sub-frame rendering timing on the CI runner makes the two halves differ by a noise floor of up to
        // ~0.0028 even when in sync (observed 0.0021–0.0028). A real desync is on the order of `moved` (>0.02),
        // so 0.004 still catches it while tolerating the noise.
        XCTAssertLessThan(apart, 0.004, "the late news does not move with its seed")
    }

    /// The window as it is on the screen right now, one pixel for each point.
    private func picture(of window: UIWindow) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
    }

    /// The seed that begins at `offset`, four bytes for each pixel.
    private func half(of image: UIImage, at offset: Int) throws -> [UInt8] {
        let side = Int(Self.side)
        let part = try XCTUnwrap(image.cgImage?.cropping(to: CGRect(x: offset, y: 0, width: side, height: side)))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(part, in: CGRect(x: 0, y: 0, width: side, height: side))
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return Array(UnsafeBufferPointer(start: bytes, count: side * side * 4))
    }

    /// The share of the pixels of `one` that have nothing like them in `other` within `reach` points.
    private func difference(_ one: [UInt8], _ other: [UInt8], reach: Int) -> Double {
        let side = Int(Self.side)
        func isAlike(_ pixel: Int, _ candidate: Int) -> Bool {
            (0..<3).allSatisfy { abs(Int(one[pixel * 4 + $0]) - Int(other[candidate * 4 + $0])) <= 40 }
        }
        let lonely = (0..<side * side).filter { pixel in
            if isAlike(pixel, pixel) { return false }
            let row = pixel / side, column = pixel % side
            for otherRow in max(0, row - reach)...min(side - 1, row + reach) {
                for otherColumn in max(0, column - reach)...min(side - 1, column + reach)
                where isAlike(pixel, otherRow * side + otherColumn) { return false }
            }
            return true
        }
        return Double(lonely.count) / Double(side * side)
    }
}
