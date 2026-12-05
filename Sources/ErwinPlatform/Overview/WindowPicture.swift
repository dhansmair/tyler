import CoreGraphics

/// A window's picture and where the window is in it. Taken with its shadow, the window sits
/// somewhere inside, the shadow around it (`devdocs/macos-behaviour.md`, Window pictures); taken
/// without, it fills the picture.
struct WindowPicture {
  let image: CGImage
  /// The window in `image`, in pixels from its top left.
  let window: CGRect
  /// Whether the window's shadow, and so its corners as macOS draws them, are in the picture.
  let hasShadow: Bool

  /// A picture the window fills.
  init(filling image: CGImage) {
    self.image = image
    window = CGRect(x: 0, y: 0, width: image.width, height: image.height)
    hasShadow = false
  }

  /// A picture with the window's shadow around it, of a window `size` pixels large; nil if a
  /// window of that size can't be told from its shadow: one not entirely opaque through its
  /// middle, or not of that size in the picture.
  init?(shadowed image: CGImage, windowSize size: CGSize) {
    guard let window = Self.locate(size, in: image) else { return nil }
    self.image = image
    self.window = window
    hasShadow = true
  }

  /// Most of a shadow's alpha is well under this, a window's at 1.
  private static let opaque: UInt8 = 230
  /// How far, in pixels, a run may be from the window's size: apps round their frames.
  private static let tolerance: CGFloat = 3

  /// ScreenCaptureKit puts the window near the top left, its shadow wider on the right and below,
  /// so a column a little right of the window's middle, and then the row through the middle of
  /// what it found, cross the window.
  private static func locate(_ size: CGSize, in image: CGImage) -> CGRect? {
    let column = min(image.width - 1, Int(size.width / 2) + (image.width - Int(size.width)) / 4)
    guard let vertical = opaqueRun(in: alpha(of: image, column: column), near: size.height)
    else { return nil }
    let row = Int(vertical.lowerBound + vertical.count / 2)
    guard let horizontal = opaqueRun(in: alpha(of: image, row: row), near: size.width)
    else { return nil }
    return CGRect(
      x: horizontal.lowerBound, y: vertical.lowerBound, width: horizontal.count,
      height: vertical.count)
  }

  /// The run of opaque pixels in `line` whose length is `length`, give or take `tolerance`.
  private static func opaqueRun(in line: [UInt8], near length: CGFloat) -> Range<Int>? {
    var start: Int?
    for (index, value) in (line + [0]).enumerated() {
      if value >= opaque {
        if start == nil { start = index }
        continue
      }
      guard let first = start else { continue }
      start = nil
      if abs(CGFloat(index - first) - length) <= tolerance { return first..<index }
    }
    return nil
  }

  /// The alpha of one column of `image`, from the top.
  private static func alpha(of image: CGImage, column: Int) -> [UInt8] {
    line(of: image, width: 1, height: image.height) { context in
      context.draw(
        image, in: CGRect(x: -column, y: 0, width: image.width, height: image.height))
    }
  }

  /// The alpha of one row of `image`, from the left; `row` counts from the top.
  private static func alpha(of image: CGImage, row: Int) -> [UInt8] {
    line(of: image, width: image.width, height: 1) { context in
      context.draw(
        image,
        in: CGRect(x: 0, y: row - image.height + 1, width: image.width, height: image.height))
    }
  }

  /// Draws into a bitmap `width` × `height` pixels large, whose drawing has its origin at the
  /// bottom left, and returns the alpha of its pixels from the top row down.
  private static func line(
    of image: CGImage, width: Int, height: Int, draw: (CGContext) -> Void
  ) -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    pixels.withUnsafeMutableBytes { buffer in
      guard let space = CGColorSpace(name: CGColorSpace.sRGB),
        let context = CGContext(
          data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
          bytesPerRow: width * 4, space: space,
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { return }
      draw(context)
    }
    return stride(from: 3, to: pixels.count, by: 4).map { pixels[$0] }
  }
}
