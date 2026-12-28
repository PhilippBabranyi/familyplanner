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
            let (left, right) = try picture(of: window)
            if start.isEmpty { start = left }
            moved = max(moved, difference(start, left))
            apart = max(apart, difference(left, right))
        }
        XCTAssertGreaterThan(moved, 0.02, "the seeds have to drift, otherwise this test proves nothing")
        XCTAssertLessThan(apart, 0.002, "the late news does not move with its seed")
    }

    /// The left and the right half of the window as it is on the screen right now, four bytes for each pixel.
    private func picture(of window: UIWindow) throws -> (left: [UInt8], right: [UInt8]) {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        let whole = try XCTUnwrap(image.cgImage)
        func half(at offset: Int) throws -> [UInt8] {
            let side = Int(Self.side)
            let part = try XCTUnwrap(whole.cropping(to: CGRect(x: offset, y: 0, width: side, height: side)))
            let context = try XCTUnwrap(CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            context.draw(part, in: CGRect(x: 0, y: 0, width: side, height: side))
            let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
            return Array(UnsafeBufferPointer(start: bytes, count: side * side * 4))
        }
        return (try half(at: 0), try half(at: Int(Self.side)))
    }

    /// The share of the pixels that differ clearly.
    private func difference(_ one: [UInt8], _ other: [UInt8]) -> Double {
        let count = one.count / 4
        let different = (0..<count).filter { pixel in
            (0..<3).contains { abs(Int(one[pixel * 4 + $0]) - Int(other[pixel * 4 + $0])) > 40 }
        }.count
        return Double(different) / Double(count)
    }
}
