import CoreGraphics
import Testing

@testable import ErwinCore

/// A 1000 × 600 display below another, so its frame doesn't start at the origin, with three
/// workspaces: 1, current, holding window 1; 2 holding window 2; 3 empty.
@Suite("OverviewZoom")
struct OverviewZoomTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 600, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 625, width: 1000, height: 575))

  private var row: OverviewScene.Row {
    let layout = OverviewLayout(display: display, count: 3, style: OverviewStyle())
    let frames = [
      CGRect(x: 0, y: 625, width: 500, height: 575),
      CGRect(x: 100, y: 700, width: 600, height: 400),
    ]
    let cards = layout.cards.enumerated().map { index, card in
      let windows = frames.indices.filter { $0 == index }.map { windowIndex in
        let miniature = layout.miniature(of: frames[windowIndex], in: card)
        return OverviewScene.Window(
          id: WindowID(UInt32(windowIndex + 1)), frame: frames[windowIndex], miniature: miniature,
          loosened: layout.loosened(miniature, in: card))
      }
      return OverviewScene.Card(
        number: index + 1, isCurrent: index == 0, frame: card, windows: windows)
    }
    return OverviewScene.Row(display: display, cards: cards)
  }

  private func card(_ number: Int) throws -> OverviewScene.Card {
    try #require(row.cards.first { $0.number == number })
  }

  @Test(arguments: [1, 2, 3])
  func atZeroTheTargetCoversTheDisplay(_ number: Int) throws {
    let zoom = OverviewZoom(row: row, target: number)
    let drawn = zoom.camera(at: 0).apply(try card(number).frame)
    #expect(drawn.isClose(to: display.frame))
  }

  @Test func atZeroTheOtherCardsWaitOffScreenBesideTheTarget() throws {
    let camera = OverviewZoom(row: row, target: 2).camera(at: 0)
    #expect(camera.apply(try card(1).frame).maxX < display.frame.minX)
    #expect(camera.apply(try card(3).frame).minX > display.frame.maxX)
  }

  @Test(arguments: [1, 2])
  func atOneTheCardsAreWhereTheLayoutPutsThem(_ number: Int) {
    let camera = OverviewZoom(row: row, target: number).camera(at: 1)
    #expect(camera == OverviewZoom.Camera(scale: 1, offset: .zero))
  }

  /// Zooming evenly: each step of progress shrinks by the same factor, and the far card comes in
  /// as the camera zooms out.
  @Test func theZoomShrinksByTheSameFactorEachStep() throws {
    let zoom = OverviewZoom(row: row, target: 1)
    let scales = stride(from: 0.0, through: 1, by: 0.25).map { zoom.camera(at: $0).scale }
    let factors = zip(scales, scales.dropFirst()).map { $1 / $0 }
    for factor in factors {
      #expect(abs(factor - factors[0]) < 1e-9)
    }
    #expect(factors[0] < 1)
    let far = try card(3).frame
    let lefts = stride(from: 0.0, through: 1, by: 0.25).map { zoom.camera(at: $0).apply(far).minX }
    #expect(zip(lefts, lefts.dropFirst()).allSatisfy { $1 < $0 })
  }

  @Test func aNumberNotInTheRowZoomsTheCurrentCard() {
    #expect(OverviewZoom(row: row, target: 9).target == 1)
    #expect(OverviewZoom(row: row, target: nil).target == 1)
  }

  @Test func aRowWithoutCardsKeepsTheCameraStill() {
    let zoom = OverviewZoom(row: OverviewScene.Row(display: display, cards: []), target: nil)
    #expect(zoom.target == nil)
    #expect(zoom.camera(at: 0) == OverviewZoom.Camera(scale: 1, offset: .zero))
  }

  @Test func aWindowGoesFromWhereItIsOnTheDisplayToALittleApart() throws {
    let zoom = OverviewZoom(row: row, target: 1)
    let window = try #require(try card(1).windows.first)
    #expect(zoom.camera(at: 0).apply(zoom.frame(of: window, at: 0)).isClose(to: window.frame))
    #expect(zoom.frame(of: window, at: 1) == window.loosened)
    #expect(zoom.frame(of: window, at: 2) == window.loosened, "past the end, it stays apart")
  }
}
