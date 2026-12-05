import CoreImage
import ErwinCore
import ErwinRuntime
import ScreenCaptureKit

/// Pictures of the overview's windows and of each display's wallpaper, taken with ScreenCaptureKit
/// (`devdocs/macos-behaviour.md`, Window pictures). Every call is asynchronous: nothing here
/// waits on the main thread. The windows are taken all at once and at full size, since the
/// overview may close into any card: the current workspaces' first, with their shadows, the
/// others handed over late. None is taken again while it is shown: a window that has just come
/// into view behind it may not have drawn yet (Ghostty's came out grey). The wallpapers are kept.
@MainActor
final class WindowCapture {
  struct Pictures {
    var windows: [WindowID: WindowPicture] = [:]
    /// By display id.
    var wallpapers: [UInt32: CGImage] = [:]
    /// The wallpaper blurred and dimmed for behind the cards, by display id.
    var backgrounds: [UInt32: CGImage] = [:]
  }

  /// A display's wallpaper and its background, and what they were made for.
  private struct Wallpaper {
    let frame: CGRect
    let blur: Double
    let taken: ContinuousClock.Instant
    let picture: CGImage
    let background: CGImage?
  }

  /// A wallpaper is taken again after this, so a new one (or a dynamic one moving on) shows.
  private static let wallpaperLife = Duration.seconds(600)
  /// Room for a window's shadow on each side of it, in points: measured at up to 111 on the
  /// right and 74 below for the focused window (`devdocs/macos-behaviour.md`).
  private static let shadowRoom: CGFloat = 140
  private static let log = ErwinLog(category: "indicator")

  private var wallpapers: [UInt32: Wallpaper] = [:]
  private let context = CIContext()
  /// ScreenCaptureKit's list of windows and displays, kept from one open to the next: fetching
  /// it took about 50 ms of each open.
  private var list: SCShareableContent?
  /// Fetching the next `list` after an open used the kept one.
  private var listing: Task<Void, Never>?

  /// Whether erwind has the Screen Recording permission.
  var isPermitted: Bool { CGPreflightScreenCaptureAccess() }

  /// Opens macOS's prompt for the permission; it shows only while the permission was never
  /// decided, and lists erwind in System Settings either way.
  func askForPermission() {
    _ = CGRequestScreenCaptureAccess()
  }

  /// What the overview needs to open: the current workspaces' windows, which the zoom starts
  /// from, and the wallpapers. The other cards' windows are handed to `late` as each comes in.
  func pictures(
    for scene: OverviewScene, late: @escaping @MainActor (WindowID, WindowPicture) -> Void
  ) async -> Pictures {
    let started = ContinuousClock.now
    let keptList = list.flatMap { covers($0, scene) ? $0 : nil }
    let fetchedList = keptList == nil ? await fetchList() : nil
    guard let content = keptList ?? fetchedList else { return Pictures() }
    let listed = keptList == nil ? "listed in \(ContinuousClock.now - started)" : "list kept"
    let windowTasks = startWindows(of: scene, in: content)
    let wallpaperTasks = startWallpapers(of: scene, in: content)
    var pictures = Pictures()
    for capture in windowTasks where capture.isCurrent {
      pictures.windows[capture.id] = await capture.task.value
    }
    if keptList != nil { renewList() }
    var taken = 0
    for (display, task) in wallpaperTasks {
      guard let wallpaper = await task.value else { continue }
      if wallpaper.taken >= started { taken += 1 }
      pictures.wallpapers[display] = wallpaper.picture
      pictures.backgrounds[display] = wallpaper.background
    }
    log.debug(
      "overview pictures taken - \(pictures.windows.count) current windows and "
        + "\(wallpaperTasks.count - taken) of \(wallpaperTasks.count) wallpapers kept, in "
        + "\(ContinuousClock.now - started) (windows \(listed))")
    let others = windowTasks.filter { !$0.isCurrent }
    Task {
      for capture in others {
        if let picture = await capture.task.value { late(capture.id, picture) }
      }
      Self.log.debug(
        "overview pictures taken - \(others.count) more windows, in \(ContinuousClock.now - started)"
      )
    }
    return pictures
  }

  private var log: ErwinLog { Self.log }

  /// Whether `list` has every window and display of `scene`. A window opened since it was
  /// fetched isn't in it, so a new list is fetched then; one closed since is in it but no longer
  /// in the scene.
  private func covers(_ list: SCShareableContent, _ scene: OverviewScene) -> Bool {
    let windows = Set(list.windows.map(\.windowID))
    let displays = Set(list.displays.map(\.displayID))
    return scene.windows.allSatisfy { windows.contains($0.id.rawValue) }
      && scene.rows.allSatisfy { displays.contains($0.display.id) }
  }

  private func fetchList() async -> SCShareableContent? {
    do {
      let fetched = try await SCShareableContent.excludingDesktopWindows(
        false, onScreenWindowsOnly: false)
      list = fetched
      return fetched
    } catch {
      log.warning("overview windows listing failed - \(error.localizedDescription)")
      return nil
    }
  }

  /// Fetches a new list for the next open, in the background.
  private func renewList() {
    guard listing == nil else { return }
    listing = Task {
      _ = await fetchList()
      listing = nil
    }
  }

  /// One window's picture being taken.
  private struct WindowTask {
    let id: WindowID
    /// On a current workspace: needed before the overview opens.
    let isCurrent: Bool
    let task: Task<WindowPicture?, Never>
  }

  /// Starts a capture of every window in the scene, so they run side by side.
  private func startWindows(
    of scene: OverviewScene, in content: SCShareableContent
  ) -> [WindowTask] {
    let shareable = Dictionary(
      content.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
    return scene.rows.flatMap { row in
      row.cards.flatMap { card in
        card.windows.compactMap { window -> WindowTask? in
          guard let found = shareable[window.id.rawValue] else {
            log.debug("overview picture skipped - #\(window.id.rawValue) - not shareable")
            return nil
          }
          // erwind's size, not ScreenCaptureKit's: its frame can be out of date.
          let size = window.frame.size
          return WindowTask(
            id: window.id, isCurrent: card.isCurrent,
            task: Task {
              await Self.picture(of: found, size: size, shadow: card.isCurrent)
            })
        }
      }
    }
  }

  /// Starts taking the wallpaper of each display whose kept one is missing or out of date, and
  /// hands back the kept ones at once.
  private func startWallpapers(
    of scene: OverviewScene, in content: SCShareableContent
  ) -> [(UInt32, Task<Wallpaper?, Never>)] {
    scene.rows.map(\.display).map { display in
      if let kept = wallpapers[display.id], isCurrent(kept, for: display, style: scene.style) {
        return (display.id, Task { kept })
      }
      return (display.id, Task { await self.takeWallpaper(of: display, in: content, scene.style) })
    }
  }

  private func isCurrent(_ kept: Wallpaper, for display: DisplayInfo, style: OverviewStyle) -> Bool
  {
    kept.frame == display.frame && kept.blur == style.blur
      && ContinuousClock.now - kept.taken < Self.wallpaperLife
  }

  /// The desktop of `display` (the windows below layer 0: its picture and icons), and its
  /// background; kept for the next time.
  private func takeWallpaper(
    of display: DisplayInfo, in content: SCShareableContent, _ style: OverviewStyle
  ) async -> Wallpaper? {
    guard let shareable = content.displays.first(where: { $0.displayID == display.id }) else {
      log.debug("overview wallpaper skipped - display \(display.id) - not shareable")
      return nil
    }
    let desktop = content.windows.filter {
      $0.windowLayer < 0 && $0.frame.intersects(display.frame)
    }
    guard
      let picture = await Self.capture(
        SCContentFilter(display: shareable, including: desktop), size: display.frame.size)
    else { return nil }
    let wallpaper = Wallpaper(
      frame: display.frame, blur: style.blur, taken: .now, picture: picture,
      background: background(from: picture, style))
    wallpapers[display.id] = wallpaper
    return wallpaper
  }

  /// A window `size` points large. With `shadow`, for a window on screen, so the overview's first
  /// frame is the window as it is on the display: ScreenCaptureKit shrinks a window and its
  /// shadow to fit the size asked for and doesn't say where the window is, so the picture has
  /// room around it and the window is found in it. Without, or where it can't be found, the
  /// window is taken without its shadow, filling its picture.
  private static func picture(
    of window: SCWindow, size: CGSize, shadow: Bool
  ) async -> WindowPicture? {
    let filter = SCContentFilter(desktopIndependentWindow: window)
    let pixels = CGFloat(filter.pointPixelScale)
    let room = CGSize(width: size.width + 2 * shadowRoom, height: size.height + 2 * shadowRoom)
    if shadow, let shadowed = await capture(filter, size: room, shadow: true),
      let picture = WindowPicture(
        shadowed: shadowed,
        windowSize: CGSize(width: size.width * pixels, height: size.height * pixels))
    {
      return picture
    }
    log.debug("overview picture without its shadow - #\(window.windowID)")
    return await capture(filter, size: size, sourceRect: CGRect(origin: .zero, size: size))
      .map(WindowPicture.init(filling:))
  }

  /// `size` in points, taken at the display's own scale.
  private static func capture(
    _ filter: SCContentFilter, size: CGSize, sourceRect: CGRect? = nil,
    shadow: Bool = false
  ) async -> CGImage? {
    let configuration = SCStreamConfiguration()
    let pixels = CGFloat(filter.pointPixelScale)
    configuration.width = max(1, Int(size.width * pixels))
    configuration.height = max(1, Int(size.height * pixels))
    if let sourceRect { configuration.sourceRect = sourceRect }
    configuration.showsCursor = false
    configuration.ignoreShadowsSingleWindow = !shadow
    return await withCheckedContinuation { continuation in
      SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration) {
        image, error in
        if let error { log.debug("overview picture failed - \(error.localizedDescription)") }
        continuation.resume(returning: image)
      }
    }
  }

  /// The wallpaper at half size, blurred as the style says.
  private func background(from wallpaper: CGImage, _ style: OverviewStyle) -> CGImage? {
    let half = CIImage(cgImage: wallpaper).transformed(by: CGAffineTransform(scaleX: 0.5, y: 0.5))
    let output = half.clampedToExtent().applyingGaussianBlur(sigma: style.blur)
      .cropped(to: half.extent)
    return context.createCGImage(output, from: half.extent)
  }
}
