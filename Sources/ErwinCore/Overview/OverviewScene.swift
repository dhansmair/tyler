import CoreGraphics

/// What the overview shows: each connected display's row of workspaces as cards, with every
/// window that can be seen at the frame it has when its workspace is in view. Parked workspaces
/// show their windows in their slots, not where they wait.
package struct OverviewScene: Equatable, Sendable {
  package struct Window: Equatable, Sendable {
    package let id: WindowID
    /// Where the window is when its workspace is in view: the size its picture is taken at.
    package let frame: CGRect
    /// The window in its card, as it is on the display.
    package let miniature: CGRect
    /// The window in its card, a little apart from the others.
    package let loosened: CGRect
  }

  package struct Card: Equatable, Sendable {
    package let number: Int
    package let isCurrent: Bool
    package let frame: CGRect
    /// From the bottom up: the tiled windows in list order, then the floating ones.
    package let windows: [Window]
  }

  /// One display's row of workspaces.
  package struct Row: Equatable, Sendable {
    package let display: DisplayInfo
    package let cards: [Card]

    /// What the current workspace's highlight goes around: the card at `position` along the
    /// row, in cards, or a frame between the two it is between (1.5 is halfway between the
    /// second and the third); without a position, the current card. Nil for a row of no cards.
    package func highlightFrame(at position: Double?) -> CGRect? {
      guard !cards.isEmpty else { return nil }
      let position = position ?? Double(cards.firstIndex(where: \.isCurrent) ?? 0)
      let first = Int(position.rounded(.down)).clamped(to: 0...max(0, cards.count - 2))
      let second = min(first + 1, cards.count - 1)
      return cards[first].frame.interpolated(
        to: cards[second].frame, by: CGFloat(position - Double(first)))
    }
  }

  package let rows: [Row]
  package let style: OverviewStyle

  /// `displays` are the connected ones; a row whose display isn't among them is left out.
  /// `current` gives a window's frame now, for the floating windows of workspaces in view.
  package init(
    rows: DisplayRows, displays: [DisplayInfo], gaps: LayoutGaps, style: OverviewStyle,
    current: (WindowID) -> CGRect?
  ) {
    self.style = style
    let builder = Builder(displays: displays, gaps: gaps, style: style)
    self.rows = rows.entries.compactMap { entry in
      displays.first { $0.key == entry.key }.map { display in
        builder.row(entry.row, on: display, current: current)
      }
    }
  }

  /// Every window shown, on every card.
  package var windows: [Window] {
    rows.flatMap { $0.cards.flatMap(\.windows) }
  }

  /// The card under `point`, in Accessibility coordinates.
  package func card(at point: CGPoint) -> Card? {
    rows.lazy.flatMap(\.cards).first { $0.frame.contains(point) }
  }

  private struct Builder {
    let displays: [DisplayInfo]
    let gaps: LayoutGaps
    let style: OverviewStyle

    func row(
      _ row: WorkspaceRow, on display: DisplayInfo, current: (WindowID) -> CGRect?
    ) -> Row {
      let layout = OverviewLayout(display: display, count: row.count, style: style)
      let cards = zip(row.indices, layout.cards).map { index, frame in
        let isCurrent = index == row.currentIndex
        let windows = placements(
          of: row[index], isCurrent: isCurrent, on: display, current: current
        )
        .map { placement in
          let miniature = layout.miniature(of: placement.frame, in: frame)
          return Window(
            id: placement.id, frame: placement.frame, miniature: miniature,
            loosened: layout.loosened(miniature, in: frame))
        }
        return Card(
          number: row.number(at: index), isCurrent: isCurrent, frame: frame, windows: windows)
      }
      return Row(display: display, cards: cards)
    }

    /// The tiled windows in their slots, then the floating ones.
    private func placements(
      of workspace: Workspace, isCurrent: Bool, on display: DisplayInfo,
      current: (WindowID) -> CGRect?
    ) -> [Placement] {
      workspace.placements(on: display, gaps: gaps)
        + workspace.shownFloatingPlacements(
          isInView: isCurrent, on: display, among: displays, current: current)
    }
  }
}
