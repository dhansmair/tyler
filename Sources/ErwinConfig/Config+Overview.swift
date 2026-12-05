import ErwinCore

extension Config {
  /// How the overview of every display's workspaces looks (`erwin overview`).
  package struct Overview: Equatable, Sendable {
    static let shrinkRange = 0.5...1.0
    static let spreadRange = 1.0...1.5
    static let blurRange = 0.0...30.0

    /// The share of its size each window keeps in a card.
    package var shrink: Double
    /// How far each window moves away from its card's centre: 1 leaves it where it is.
    package var spread: Double
    /// The blur on the wallpaper behind the cards, in points; 0 leaves it sharp.
    package var blur: Double

    /// The defaults are the style's, so the two can't drift apart.
    package init(
      shrink: Double = OverviewStyle().shrink, spread: Double = OverviewStyle().spread,
      blur: Double = OverviewStyle().blur
    ) {
      self.shrink = shrink
      self.spread = spread
      self.blur = blur
    }
  }
}

extension Config.Overview {
  init(_ value: TOMLValue) throws(ConfigError) {
    self = try Section.read("overview", value, into: Self(), Self.settings)
  }

  /// The keys of `[overview]`, and how each is read.
  static let settings: [Setting<Self>] = [
    Setting(
      "shrink",
      read: { overview, value, name throws(ConfigError) in
        overview.shrink = try Section.number(value, name, in: shrinkRange)
      }, write: { .float($0.shrink) }),
    Setting(
      "spread",
      read: { overview, value, name throws(ConfigError) in
        overview.spread = try Section.number(value, name, in: spreadRange)
      }, write: { .float($0.spread) }),
    Setting(
      "blur",
      read: { overview, value, name throws(ConfigError) in
        overview.blur = try Section.number(value, name, in: blurRange, unit: "points")
      }, write: { .float($0.blur) }),
  ]
}

extension OverviewStyle {
  package init(_ config: Config) {
    self.init(
      shrink: config.overview.shrink, spread: config.overview.spread, blur: config.overview.blur,
      duration: .milliseconds(config.animations.overview))
  }
}
