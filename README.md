# EZGIF

A dark, image-led GIF utility for iOS (formerly GIF Studio): a Home screen built to the
supplied design, a six-tool GIF editor, and three creation flows that turn videos, photos and Live Photos
into real animated GIFs you can save to your photo library.

Flutter stable (3.44 / Dart 3.12), portrait-first, iOS 15+. The GIF engine uses one Dart
package (`image`), and the only plugin is Superwall, for paywalls. The photo picker, video
frames, saving and sharing are written in Swift in the Runner target.

## Install

EZGIF runs on iPhone and in the iOS Simulator, so you need a Mac with:

* [Xcode](https://apps.apple.com/app/xcode/id497799835). Open it once, so it can finish setting itself up.
* [Flutter](https://docs.flutter.dev/get-started/install) 3.44 or later
* [CocoaPods](https://guides.cocoapods.org/using/getting-started.html)

### In the simulator

1. Get the code:

   ```bash
   git clone https://github.com/thakker2003/ezgif.git
   cd ezgif
   flutter pub get
   ```

2. With Xcode 27, open `ios/Podfile` and add the three `target.build_configurations` lines, so that its last
   block looks like this:

   ```ruby
   post_install do |installer|
     installer.pods_project.targets.each do |target|
       flutter_additional_ios_build_settings(target)
       target.build_configurations.each do |config|
         config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
       end
     end
   end
   ```

   Without them the build stops with "Target Integrity: The iOS Simulator deployment target
   'IPHONEOS_DEPLOYMENT_TARGET' is set to 13.0".

3. Open a simulator and run the app. The first build takes a few minutes:

   ```bash
   open -a Simulator
   flutter run
   ```

### On your iPhone

1. Follow steps 1 and 2 above, then open `ios/Runner.xcworkspace` in Xcode (not `Runner.xcodeproj`, which
   can't find the plugin).
2. Under Runner > Signing & Capabilities, choose your own team and change the bundle identifier to one of your own.
3. Connect the iPhone, turn on Developer Mode in Settings > Privacy & Security, and run `flutter run --release`.
4. If the iPhone doesn't trust the app yet, allow it in Settings > General > VPN & Device Management.

The Android project builds only the shell of the app: the picker, video frames and saving are written for iOS.

### Tests

```bash
flutter test
flutter analyze
```

### Optional keys

Every photo is bundled under `assets/images/`. No keys are committed, and the app builds
and runs without them. Two optional services switch on when you supply your own:

* **Firebase** (cloud copies of GIFs): copy `assets/firebase/GoogleService-Info.example.plist`
  to `assets/firebase/GoogleService-Info.plist` and fill it in, or download the real file
  from the Firebase console. It is gitignored.
* **Superwall** (paywalls): `flutter run --dart-define=SUPERWALL_API_KEY=your_public_key`.
  Without it the built-in premium sheet is shown.

The picker, Files import, Live Photo movie, video frame extraction, Photos saving and the
share sheet all live in `ios/Runner/MediaChannel.swift` behind a single method channel
(`gif_studio/media`), which is why none of them needs a plugin.

Permissions used: `NSPhotoLibraryUsageDescription` (reading a Live Photo's motion half)
and `NSPhotoLibraryAddUsageDescription` (saving an exported GIF). The photo picker itself
needs no permission.

## Structure

```
lib/
  main.dart / app.dart          portrait lock, dark theme, text-scale clamp
  theme/app_theme.dart          colour, radius, shadow and decoration tokens
  core/
    media/media_gateway.dart    typed wrapper over the native channel
    gif/
      gif_frame.dart            frame decode (GIF/stills/synthesised motion)
      edit_state.dart           crop, text, speed, effect and output settings
      gif_document.dart         the immutable editable document
      gif_composer.dart         one painter for preview AND export
      gif_exporter.dart         compose → quantise on an isolate → .gif
  models/, data/                content, project store, asset keys
  utils/                        haptics, toasts, reduced-motion, settings
  screens/
    home/                       home_screen.dart + home_metrics.dart (solver)
    editor/
      editor_controller.dart    document, selection, playback, undo/redo
      editor_screen.dart        header, stage, filmstrip, tools, panels
      export_sheet.dart         progress → Save to Photos / Share
      panels/                   frames, crop, text, speed, effects, more
      widgets/                  stage + crop/text overlays, chrome, panel kit
    create/
      create_flow.dart          every entry point into the editor
      source_picker.dart        the expanding-card presentation layer
      movie_to_gif_screen.dart  Video → GIF and Live Photo → GIF
      photos_to_gif_screen.dart Photos → GIF
    settings/settings_screen.dart
  widgets/                      Home cards, premium page route, sheets
ios/Runner/MediaChannel.swift   picker, Files, Live Photo, frames, save, share
```

## The GIF engine

`GifComposer` is the single source of truth for what a frame looks like: the editor stage,
the effect swatches and the exporter all call the same paint routine, so the preview is
literally what gets encoded. Export renders each frame through `Picture.toImage`, then a
background isolate quantises and writes a real animated GIF (`image` package) with
per-frame delays, loop count and colour depth from the document.

Verified end-to-end on the simulator: a 4s test movie → 8 natively extracted frames →
edited → encoded to a 47 KB GIF → saved to Photos → reopened from disk with its 8 frames
intact. A real animated GIF decodes with its per-frame delays preserved (120 ms).

## Editor

| Tool | What it does |
| --- | --- |
| Frames | Add frames from the library, duplicate, delete, per-frame duration, multi-select |
| Crop | Draggable crop with rule-of-thirds, aspect presets, 90° rotation, free/locked ratio |
| Text | Multiple overlays, drag to place, 5 fonts, colour, B/I/U/S, shadow, appear window |
| Speed | Presets plus a fine slider; shows the original vs new duration |
| Effects | 15 looks across 6 categories, live swatches of the real frame, intensity |
| More | Resize, Rotate, Flip H/V, Reverse, Loop, Boomerang, Compress, Canvas Size, Watermark, GIF Info (Overlay Image is a stub) |

Plus playback with a scrubbable timeline, a filmstrip that follows the playhead, rename,
undo/redo, fullscreen preview, and an Export sheet that saves to Photos or shares.

## Create flows and Quick Tools

Tapping a Create card expands the card's own artwork into a presentation layer: the
artwork flies along an arc (Hero with `MaterialRectCenterArcTween`), the screen blurs
behind it, the panel scales up on an `easeOutQuint`, its rows settle a beat later, and the
artwork starts *playing* — real ocean footage for Video (20 frames in a sprite sheet, so
no video plugin), a photo slideshow for Photos, a Live-Photo push-in for Live Photo. Then:

* **Video → GIF** — trim range, frame rate, frame count, then native frame extraction.
* **Photos → GIF** — reorderable strip, per-frame duration, add more photos.
* **Live Photo → GIF** — pulls the paired movie off the asset via `PHAssetResource`.

The Quick Tools use the same layer: pick a GIF, and the editor opens directly on that
tool — Compress and Resize land on their More-panel options, Speed/Crop/Text/Frames on
their own tabs, Reverse and Loop on theirs.

Everything lands in the same editor. Recent shows only GIFs this app actually made: it
starts on an empty state, and every export appears there as a real animated GIF that can
be reopened, shared, duplicated, renamed or deleted for real.

## The layout solver

Home does not scroll, so `HomeMetrics.resolve()` solves the geometry once per build
against the real viewport. Preferred values are calibrated to the design at 430 x 932pt;
when a device is shorter, space is reclaimed in a fixed order of priority:

1. whitespace (section gaps, down to 55%),
2. the hero and the three card rows, split evenly, each with its own floor,
3. type, scaled down by at most 14%.

Every card puts its artwork in an `Expanded`/`Flexible`, so a shorter row crops the image
rather than overflowing. Widget tests assert no overflow and no `Scrollable` at 320x568,
375x667, 393x852, 430x932 and 440x956.

## Interactions

| Element | Behaviour |
| --- | --- |
| Any card | press scale + spring back, one light haptic |
| Edit GIF hero / CTA | Choose a GIF sheet → real photo picker or Files → editor |
| Hero preview | loops a slow pan/zoom; play-pause toggles it |
| Timeline | playhead animates, drag or tap to scrub (the preview follows) |
| Video card | play badge breathes |
| Photos card | one collage tile crossfades to another photo every 2.6s |
| Live Photo card | long-press slowly zooms the frame, releases back |
| Quick tools | icon animates once on tap (< 400ms), then a placeholder toast |
| Create cards | card artwork expands into the source picker, then the build screen |
| See all | tools sheet / recent projects sheet |
| Recent item | opens in the editor; long-press for Edit/Share/Duplicate/Rename/Delete |
| Settings | Upgrade to Premium, Haptics, Contact Us, Privacy Policy, Terms |
| Recent long-press or ••• | Edit / Share / Duplicate / Rename / Delete (mocked) |
| Settings gear | minimal Settings screen, including photo credits |

Sections enter on load with an 80ms stagger (opacity + 11px rise). Everything animated
honours `MediaQuery.disableAnimations`.

## Deliberate deviations from the brief

* The written brief asked for feature chips (Frames / Text / Crop / Speed / Effects) and a
  `+ Choose GIF` pill in the hero. The screenshot — named as the visual source of truth —
  has neither: it has a circular purple arrow button and no chips, and the screen has to
  fit without scrolling. The screenshot won.
* Recent cards show a duration badge bottom-left and a small ••• bottom-right (the design
  shows •••, the brief asks for the duration); long-press opens the same menu. No file
  sizes, per the brief.
* The third Create card reads "Live Photo / to GIF" on two lines like its siblings instead
  of the design's single clipped line.
* Accessibility text scale is clamped to 1.15 because the screen is a fixed, non-scrolling
  layout.
* The picker, gallery save and video decoding are hand-written Swift in the app target
  rather than plugins (`image_picker`, `gal`, `video_thumbnail`). Plugins would reintroduce
  CocoaPods, which is what made `Runner.xcodeproj` fail with
  `Module 'image_picker_ios' not found`; custom Swift was needed for Live Photos anyway.
* iOS hands apps only the still frame of a Live Photo through the picker, so the motion
  half is fetched from the asset's paired-video resource. If an asset has none, the editor
  says so and animates the still instead of pretending.
* "Overlay Image" in More Tools is a stub; every other tool there is functional.
* Premium is a real paywall screen with no billing behind it — the CTA says so rather
  than faking a purchase. Privacy Policy and Terms ship as clearly-labelled draft copy,
  and Contact Us opens Mail to `hello@ezgif.app` (change it in `SettingsScreen`).
* The expanded Video card plays a licensed footage loop rather than a real video file —
  a true video player would mean a native `AVPlayer` platform view and a licensed clip.
* Photo credits moved out of Settings on request; attribution now lives only in
  `ASSET_CREDITS.md`, so put it back in-app before shipping publicly.
* Home stays non-scrolling; the editor and the create screens scroll where they must.
* No real `.gif` files ship: previews simulate motion with pan/zoom and crossfades, as the
  brief allows. `assets/gifs/` is therefore absent.

Image credits and licences: [`ASSET_CREDITS.md`](ASSET_CREDITS.md), also surfaced in-app
under Settings → Photo credits.
