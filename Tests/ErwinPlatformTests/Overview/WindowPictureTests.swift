import CoreGraphics
import Testing

@testable import ErwinPlatform

/// Pictures drawn as ScreenCaptureKit gives a window with its shadow: 400 × 300 pixels, the window
/// 200 × 120 at 30, 20 from the top left, a shadow half as opaque around it.
@Suite("WindowPicture")
struct WindowPictureTests {
  private static let window = CGRect(x: 30, y: 20, width: 200, height: 120)

  /// `windowAlpha` is the window's own opacity; `shadow` how far its shadow reaches.
  private func picture(windowAlpha: CGFloat = 1, shadow: CGFloat = 25) throws -> CGImage {
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(
      CGContext(
        data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 1600, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    // Drawn from the top left, as the picture is read.
    context.translateBy(x: 0, y: 300)
    context.scaleBy(x: 1, y: -1)
    context.setFillColor(CGColor(gray: 0, alpha: 0.5))
    context.fill(Self.window.insetBy(dx: -shadow, dy: -shadow))
    context.clear(Self.window)
    context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.6, alpha: windowAlpha))
    context.fill(Self.window)
    return try #require(context.makeImage())
  }

  @Test func findsTheWindowInItsShadow() throws {
    let found = try #require(
      WindowPicture(shadowed: try picture(), windowSize: Self.window.size))
    #expect(found.window == Self.window)
    #expect(found.hasShadow)
  }

  @Test func aWindowOfAnotherSizeIsntFound() throws {
    #expect(
      WindowPicture(shadowed: try picture(), windowSize: CGSize(width: 260, height: 120)) == nil)
  }

  @Test func aTranslucentWindowIsntFound() throws {
    let translucent = try picture(windowAlpha: 0.6)
    #expect(WindowPicture(shadowed: translucent, windowSize: Self.window.size) == nil)
  }

  @Test func aPictureWithoutAShadowIsAllWindow() throws {
    let image = try picture(shadow: 0)
    let filling = WindowPicture(filling: image)
    #expect(filling.window == CGRect(x: 0, y: 0, width: 400, height: 300))
    #expect(!filling.hasShadow)
  }
}
