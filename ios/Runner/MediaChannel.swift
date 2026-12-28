import AVFoundation
import Flutter
import Photos
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// Everything EZGIF needs from the system, implemented directly in the
/// app target so the project stays free of CocoaPods/SPM dependencies:
///
/// * `pick`            — PHPicker (photos, videos, Live Photos) or the Files browser
/// * `videoInfo`       — duration and natural size of a movie
/// * `videoFrames`     — decode N frames of a movie to PNGs via AVAssetImageGenerator
/// * `saveGifToPhotos` — write a finished .gif into the user's photo library
/// * `share`           — UIActivityViewController for the exported file
/// * `openUrl`         — hand a mailto:/https: link to the system
final class MediaChannel: NSObject {
  static let channelName = "gif_studio/media"

  private var pendingResult: FlutterResult?
  private var pickKind: String = "image"
  private var pickMaxEdge: Int = 1440

  /// The picker currently on screen. Held weakly so a controller that iOS has
  /// already torn down cannot keep the channel looking busy forever.
  private weak var presentedPicker: UIViewController?

  /// Fires if a selection never finishes loading (an iCloud asset that will not
  /// download, say) so a stuck request can never wedge every later pick.
  private var loadWatchdog: DispatchWorkItem?

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: MediaChannel.channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  // MARK: - Dispatch

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "pick":
      pick(args: args, result: result)
    case "videoInfo":
      videoInfo(args: args, result: result)
    case "videoFrames":
      videoFrames(args: args, result: result)
    case "saveGifToPhotos":
      saveGifToPhotos(args: args, result: result)
    case "share":
      share(args: args, result: result)
    case "openUrl":
      openUrl(args: args, result: result)
    case "appDirectory":
      result(MediaChannel.appDirectory().path)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Picking

  private func pick(args: [String: Any], result: @escaping FlutterResult) {
    // A request left over from a picker the user dismissed is not a reason to
    // refuse the next one: cancel the stale request and serve this one. Only a
    // picker that is genuinely still on screen blocks.
    var recovered = false
    if pendingResult != nil {
      if let open = presentedPicker, open.presentingViewController != nil, !open.isBeingDismissed {
        result(FlutterError(code: "busy", message: "A picker is already open", details: nil))
        return
      }
      cancelPending()
      recovered = true
    }

    let source = args["source"] as? String ?? "library"
    pickKind = args["kind"] as? String ?? "image"
    pickMaxEdge = args["maxEdge"] as? Int ?? 1440
    let limit = args["limit"] as? Int ?? 1
    pendingResult = result

    let show: () -> Void = { [weak self] in
      guard let self else { return }
      if source == "files" {
        self.presentDocumentPicker(limit: limit)
      } else {
        self.presentPhotoPicker(limit: limit)
      }
    }
    // Give a dismissing controller a runloop turn to leave the hierarchy before
    // the replacement goes up, or UIKit drops the presentation on the floor.
    if recovered {
      DispatchQueue.main.async(execute: show)
    } else {
      show()
    }
  }

  /// Resolves an abandoned request as "nothing picked" and clears the screen.
  private func cancelPending() {
    loadWatchdog?.cancel()
    loadWatchdog = nil
    if let open = presentedPicker, open.presentingViewController != nil {
      open.dismiss(animated: false)
    }
    presentedPicker = nil
    finish(with: [])
  }

  private func presentPhotoPicker(limit: Int) {
    var config = PHPickerConfiguration(photoLibrary: .shared())
    config.selectionLimit = limit
    config.preferredAssetRepresentationMode = .current
    switch pickKind {
    case "video": config.filter = .videos
    case "livePhoto": config.filter = .livePhotos
    default: config.filter = .images
    }
    let picker = PHPickerViewController(configuration: config)
    picker.delegate = self
    present(picker)
  }

  private func presentDocumentPicker(limit: Int) {
    var types: [UTType] = [.image, .gif]
    if pickKind == "video" { types = [.movie, .video, .mpeg4Movie, .quickTimeMovie] }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
    picker.allowsMultipleSelection = limit > 1
    picker.delegate = self
    present(picker)
  }

  private func present(_ controller: UIViewController, attempt: Int = 0) {
    guard let top = MediaChannel.topViewController else {
      finish(with: FlutterError(code: "no_window", message: "No window to present from", details: nil))
      return
    }
    // Something is still on its way out (or in). Retry briefly rather than
    // presenting into a transition, which UIKit silently ignores.
    if top.isBeingDismissed || top.presentedViewController != nil {
      guard attempt < 12 else {
        presentedPicker = nil
        finish(with: [])
        return
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
        self?.present(controller, attempt: attempt + 1)
      }
      return
    }
    presentedPicker = controller
    // Catches a swipe-to-dismiss that never reaches the picker's own delegate.
    controller.presentationController?.delegate = self
    top.present(controller, animated: true)
  }

  // MARK: - Item conversion

  /// Turns a picker selection into a payload Dart can open: GIFs are passed
  /// through untouched so their animation survives, everything else is
  /// normalised to PNG (iOS hands out HEIC, which Dart cannot decode).
  private func describeImage(at url: URL, assetId: String?) -> [String: Any]? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    let type = CGImageSourceGetType(source) as String?
    let isGif = type == UTType.gif.identifier
    let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    let width = (props?[kCGImagePropertyPixelWidth] as? Int) ?? 0
    let height = (props?[kCGImagePropertyPixelHeight] as? Int) ?? 0

    if isGif {
      let frameCount = CGImageSourceGetCount(source)
      return [
        "path": url.path,
        "kind": "gif",
        "width": width,
        "height": height,
        "frameCount": frameCount,
        "assetId": assetId ?? "",
      ]
    }

    guard let scaled = MediaChannel.thumbnail(from: source, maxEdge: pickMaxEdge),
          let out = MediaChannel.writePng(scaled, name: "pick-\(UUID().uuidString).png")
    else { return nil }
    return [
      "path": out.path,
      "kind": "image",
      "width": scaled.width,
      "height": scaled.height,
      "frameCount": 1,
      "assetId": assetId ?? "",
    ]
  }

  private func describeVideo(at url: URL, assetId: String?, livePhotoStill: String? = nil) -> [String: Any] {
    let asset = AVURLAsset(url: url)
    let track = asset.tracks(withMediaType: .video).first
    let size = track?.naturalSize.applying(track?.preferredTransform ?? .identity) ?? .zero
    var payload: [String: Any] = [
      "path": url.path,
      "kind": livePhotoStill == nil ? "video" : "livePhoto",
      "width": Int(abs(size.width)),
      "height": Int(abs(size.height)),
      "durationMs": Int(CMTimeGetSeconds(asset.duration) * 1000),
      "assetId": assetId ?? "",
    ]
    if let still = livePhotoStill { payload["stillPath"] = still }
    return payload
  }

  // MARK: - Live Photo

  /// PHPicker hands over the still frame only; the motion half lives on the
  /// asset as a paired-video resource.
  private func loadLivePhoto(assetId: String, still: URL?, completion: @escaping ([String: Any]?) -> Void) {
    MediaChannel.requestReadAuthorization { granted in
      guard granted else { completion(nil); return }
      guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetId], options: nil).firstObject else {
        completion(nil)
        return
      }
      let resources = PHAssetResource.assetResources(for: asset)
      guard let paired = resources.first(where: { $0.type == .fullSizePairedVideo })
        ?? resources.first(where: { $0.type == .pairedVideo }) else {
        completion(nil)
        return
      }
      let dest = MediaChannel.tempURL(name: "live-\(UUID().uuidString).mov")
      let options = PHAssetResourceRequestOptions()
      options.isNetworkAccessAllowed = true
      PHAssetResourceManager.default().writeData(for: paired, toFile: dest, options: options) { error in
        if error != nil {
          completion(nil)
        } else {
          completion(self.describeVideo(at: dest, assetId: assetId, livePhotoStill: still?.path ?? ""))
        }
      }
    }
  }

  // MARK: - Video

  private func videoInfo(args: [String: Any], result: @escaping FlutterResult) {
    guard let path = args["path"] as? String else {
      result(FlutterError(code: "bad_args", message: "path required", details: nil))
      return
    }
    let asset = AVURLAsset(url: URL(fileURLWithPath: path))
    let track = asset.tracks(withMediaType: .video).first
    let size = track?.naturalSize.applying(track?.preferredTransform ?? .identity) ?? .zero
    result([
      "durationMs": Int(CMTimeGetSeconds(asset.duration) * 1000),
      "width": Int(abs(size.width)),
      "height": Int(abs(size.height)),
    ])
  }

  private func videoFrames(args: [String: Any], result: @escaping FlutterResult) {
    guard let path = args["path"] as? String else {
      result(FlutterError(code: "bad_args", message: "path required", details: nil))
      return
    }
    let startMs = args["startMs"] as? Int ?? 0
    let endMs = args["endMs"] as? Int ?? 0
    let count = max(1, min(args["count"] as? Int ?? 8, 60))
    let maxEdge = args["maxEdge"] as? Int ?? 480

    let asset = AVURLAsset(url: URL(fileURLWithPath: path))
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.requestedTimeToleranceBefore = .zero
    generator.requestedTimeToleranceAfter = .zero
    generator.maximumSize = CGSize(width: maxEdge, height: maxEdge)

    let durationMs = Int(CMTimeGetSeconds(asset.duration) * 1000)
    let from = max(0, min(startMs, durationMs))
    let to = endMs > from ? min(endMs, durationMs) : durationMs
    let span = max(1, to - from)
    let step = count == 1 ? 0 : Double(span) / Double(count - 1)

    let times: [NSValue] = (0..<count).map { index in
      let ms = Double(from) + step * Double(index)
      return NSValue(time: CMTime(seconds: ms / 1000.0, preferredTimescale: 600))
    }

    var paths = [String?](repeating: nil, count: count)
    var handled = 0
    let lock = NSLock()

    generator.generateCGImagesAsynchronously(forTimes: times) { requested, image, _, _, _ in
      var slot = 0
      let requestedMs = CMTimeGetSeconds(requested) * 1000
      if step > 0 {
        slot = Int(((requestedMs - Double(from)) / step).rounded())
      }
      slot = max(0, min(count - 1, slot))
      if let image, let url = MediaChannel.writePng(image, name: "frame-\(UUID().uuidString).png") {
        lock.lock(); paths[slot] = url.path; lock.unlock()
      }
      lock.lock()
      handled += 1
      let done = handled == count
      lock.unlock()
      if done {
        let ordered = paths.compactMap { $0 }
        DispatchQueue.main.async {
          if ordered.isEmpty {
            result(FlutterError(code: "decode_failed", message: "Could not read frames from this video", details: nil))
          } else {
            result(["paths": ordered, "startMs": from, "endMs": to])
          }
        }
      }
    }
  }

  // MARK: - Saving and sharing

  private func saveGifToPhotos(args: [String: Any], result: @escaping FlutterResult) {
    guard let path = args["path"] as? String else {
      result(FlutterError(code: "bad_args", message: "path required", details: nil))
      return
    }
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
      guard status == .authorized || status == .limited else {
        DispatchQueue.main.async {
          result(FlutterError(code: "denied", message: "Photos access was denied", details: nil))
        }
        return
      }
      PHPhotoLibrary.shared().performChanges {
        let request = PHAssetCreationRequest.forAsset()
        let options = PHAssetResourceCreationOptions()
        options.originalFilename = URL(fileURLWithPath: path).lastPathComponent
        request.addResource(with: .photo, fileURL: URL(fileURLWithPath: path), options: options)
      } completionHandler: { success, error in
        DispatchQueue.main.async {
          if success {
            result(true)
          } else {
            result(FlutterError(code: "save_failed", message: error?.localizedDescription ?? "Could not save", details: nil))
          }
        }
      }
    }
  }

  private func share(args: [String: Any], result: @escaping FlutterResult) {
    guard let path = args["path"] as? String, let top = MediaChannel.topViewController else {
      result(false)
      return
    }
    let controller = UIActivityViewController(
      activityItems: [URL(fileURLWithPath: path)], applicationActivities: nil)
    controller.popoverPresentationController?.sourceView = top.view
    controller.popoverPresentationController?.sourceRect = CGRect(
      x: top.view.bounds.midX, y: top.view.bounds.maxY - 40, width: 1, height: 1)
    top.present(controller, animated: true)
    result(true)
  }

  /// Hands a URL (mailto:, https:, …) to the system.
  private func openUrl(args: [String: Any], result: @escaping FlutterResult) {
    guard let raw = args["url"] as? String, let url = URL(string: raw) else {
      result(false)
      return
    }
    guard UIApplication.shared.canOpenURL(url) else {
      result(false)
      return
    }
    UIApplication.shared.open(url, options: [:]) { opened in
      DispatchQueue.main.async { result(opened) }
    }
  }

  // MARK: - Helpers

  private func finish(with value: Any?) {
    loadWatchdog?.cancel()
    loadWatchdog = nil
    presentedPicker = nil
    guard let pending = pendingResult else { return }
    pendingResult = nil
    DispatchQueue.main.async { pending(value) }
  }

  private static var topViewController: UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let windows = scenes.flatMap { $0.windows }
    let window = windows.first(where: { $0.isKeyWindow }) ?? windows.first
    var controller = window?.rootViewController
    while let presented = controller?.presentedViewController { controller = presented }
    return controller
  }

  private static func requestReadAuthorization(_ completion: @escaping (Bool) -> Void) {
    let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    if status == .authorized || status == .limited {
      completion(true)
      return
    }
    PHPhotoLibrary.requestAuthorization(for: .readWrite) { new in
      completion(new == .authorized || new == .limited)
    }
  }

  /// Application Support, created on demand — the app's own persistent corner,
  /// used by the Dart side to keep the signed-in user between launches.
  static func appDirectory() -> URL {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents")
    let dir = base.appendingPathComponent("gif_studio", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  private static func tempURL(name: String) -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("gif_studio", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.appendingPathComponent(name)
  }

  private static func thumbnail(from source: CGImageSource, maxEdge: Int) -> CGImage? {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: maxEdge,
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  }

  private static func writePng(_ image: CGImage, name: String) -> URL? {
    let url = tempURL(name: name)
    guard let destination = CGImageDestinationCreateWithURL(
      url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { return nil }
    return url
  }

  private static func copyToTemp(_ url: URL) -> URL? {
    let dest = tempURL(name: "\(UUID().uuidString)-\(url.lastPathComponent)")
    try? FileManager.default.removeItem(at: dest)
    do {
      try FileManager.default.copyItem(at: url, to: dest)
      return dest
    } catch {
      return nil
    }
  }
}

// MARK: - PHPickerViewControllerDelegate

extension MediaChannel: PHPickerViewControllerDelegate {
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard !results.isEmpty else {
      finish(with: [])
      return
    }

    let group = DispatchGroup()
    var payloads = [Int: [String: Any]]()
    let lock = NSLock()
    let wantsVideo = pickKind == "video"
    let wantsLive = pickKind == "livePhoto"
    let count = results.count

    // If any provider never calls back, hand over whatever did load rather than
    // leaving the request — and every later pick — hanging.
    let deliver = { [weak self] in
      lock.lock()
      let ordered = (0..<count).compactMap { payloads[$0] }
      lock.unlock()
      self?.finish(with: ordered)
    }
    let watchdog = DispatchWorkItem(block: deliver)
    loadWatchdog = watchdog
    DispatchQueue.main.asyncAfter(deadline: .now() + 30, execute: watchdog)

    for (index, result) in results.enumerated() {
      group.enter()
      let provider = result.itemProvider
      let assetId = result.assetIdentifier

      let typeIdentifier = wantsVideo ? UTType.movie.identifier : UTType.image.identifier
      provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { url, _ in
        guard let url, let copied = MediaChannel.copyToTemp(url) else {
          group.leave()
          return
        }
        if wantsLive, let assetId {
          self.loadLivePhoto(assetId: assetId, still: copied) { payload in
            if let payload {
              lock.lock(); payloads[index] = payload; lock.unlock()
            } else if let still = self.describeImage(at: copied, assetId: assetId) {
              // No motion half available — hand back the still so the caller
              // can decide what to do instead of failing silently.
              var fallback = still
              fallback["kind"] = "image"
              fallback["livePhotoUnavailable"] = true
              lock.lock(); payloads[index] = fallback; lock.unlock()
            }
            group.leave()
          }
          return
        }
        if wantsVideo {
          let payload = self.describeVideo(at: copied, assetId: assetId)
          lock.lock(); payloads[index] = payload; lock.unlock()
        } else if let payload = self.describeImage(at: copied, assetId: assetId) {
          lock.lock(); payloads[index] = payload; lock.unlock()
        }
        group.leave()
      }
    }

    group.notify(queue: .main, execute: deliver)
  }
}

// MARK: - UIAdaptivePresentationControllerDelegate

extension MediaChannel: UIAdaptivePresentationControllerDelegate {
  /// Swipe-to-dismiss. `finish` ignores the second call when the picker's own
  /// delegate already reported the same dismissal.
  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    presentedPicker = nil
    finish(with: [])
  }
}

// MARK: - UIDocumentPickerDelegate

extension MediaChannel: UIDocumentPickerDelegate {
  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    var payloads = [[String: Any]]()
    for url in urls {
      guard let copied = MediaChannel.copyToTemp(url) else { continue }
      if pickKind == "video" {
        payloads.append(describeVideo(at: copied, assetId: nil))
      } else if let payload = describeImage(at: copied, assetId: nil) {
        payloads.append(payload)
      }
    }
    finish(with: payloads)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(with: [])
  }
}
