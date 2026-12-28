/// Every image on the Home screen ships inside the bundle — nothing is
/// fetched from the network at runtime.
abstract final class AppAssets {
  /// The app mark itself, shown on the splash. Same artwork as the iOS icon.
  static const String logo = 'assets/images/app_logo.png';

  static const String waterfall = 'assets/images/waterfall_hero.jpg';
  static const String surfer = 'assets/images/surfer.jpg';
  static const String retriever = 'assets/images/retriever.jpg';
  static const String corgi = 'assets/images/corgi.jpg';
  static const String neonStreet = 'assets/images/neon_street.jpg';
  static const String coolCat = 'assets/images/cool_cat.jpg';

  /// Sprite sheet of real ocean footage (20 frames, 5x4) played in the
  /// Video → GIF presentation layer. Loaded on demand, not precached.
  static const String waveClip = 'assets/images/wave_clip.jpg';
  static const int waveClipColumns = 5;
  static const int waveClipRows = 4;
  static const int waveClipFrames = 20;

  /// Tiles used by the "Photos → GIF" collage.
  static const String mountainLake = 'assets/images/mountain_lake.jpg';
  static const String mountains = 'assets/images/mountains.jpg';
  static const String plant = 'assets/images/plant.jpg';
  static const String coffee = 'assets/images/coffee.jpg';
  static const String palm = 'assets/images/palm.jpg';
  static const String cityDusk = 'assets/images/city_dusk.jpg';

  /// Fixed collage layout, matching the six-up grid in the design.
  static const List<String> collage = <String>[
    mountainLake,
    plant,
    cityDusk,
    retriever,
    coffee,
    palm,
  ];

  /// One alternate per collage slot, all outside the base set so two tiles can
  /// never show the same photo mid-crossfade.
  /// Photos the Photos → GIF presentation layer cycles through.
  static const List<String> slideshow = <String>[
    mountainLake,
    palm,
    cityDusk,
    coffee,
    mountains,
    plant,
  ];

  static const List<String> collageAlternates = <String>[
    mountains,
    waterfall,
    neonStreet,
    corgi,
    coolCat,
    surfer,
  ];

  static const List<String> precacheOnStartup = <String>[
    waterfall,
    surfer,
    retriever,
    corgi,
    neonStreet,
    coolCat,
    ...collage,
    mountains,
  ];
}
