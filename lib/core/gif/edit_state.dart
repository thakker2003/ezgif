import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

// ---------------------------------------------------------------------------
// Crop / orientation
// ---------------------------------------------------------------------------

@immutable
class CropAspect {
  const CropAspect(this.id, this.label, this.ratio);

  /// `null` ratio means "leave it as it is" / free-form.
  final String id;
  final String label;
  final double? ratio;

  static const CropAspect original = CropAspect('original', 'Original', null);
  static const CropAspect square = CropAspect('1:1', '1:1', 1);
  static const CropAspect fourFive = CropAspect('4:5', '4:5', 4 / 5);
  static const CropAspect sixteenNine = CropAspect('16:9', '16:9', 16 / 9);
  static const CropAspect nineSixteen = CropAspect('9:16', '9:16', 9 / 16);
  static const CropAspect custom = CropAspect('custom', 'Custom', null);

  static const List<CropAspect> all = <CropAspect>[
    original,
    square,
    fourFive,
    sixteenNine,
    nineSixteen,
    custom,
  ];
}

@immutable
class CropSettings {
  const CropSettings({
    this.rect = const Rect.fromLTRB(0, 0, 1, 1),
    this.aspectId = 'original',
    this.quarterTurns = 0,
    this.flipH = false,
    this.flipV = false,
    this.locked = false,
  });

  /// Normalised (0…1) inside the *rotated* source, so the numbers match what
  /// the crop overlay shows on screen.
  final Rect rect;
  final String aspectId;
  final int quarterTurns;
  final bool flipH;
  final bool flipV;

  /// Ratio lock — the overlay keeps the current aspect while dragging.
  final bool locked;

  bool get isIdentity =>
      rect == const Rect.fromLTRB(0, 0, 1, 1) && quarterTurns == 0 && !flipH && !flipV;

  int get degrees => (quarterTurns % 4) * 90;

  CropAspect get aspect => CropAspect.all.firstWhere(
    (CropAspect a) => a.id == aspectId,
    orElse: () => CropAspect.original,
  );

  CropSettings copyWith({
    Rect? rect,
    String? aspectId,
    int? quarterTurns,
    bool? flipH,
    bool? flipV,
    bool? locked,
  }) {
    return CropSettings(
      rect: rect ?? this.rect,
      aspectId: aspectId ?? this.aspectId,
      quarterTurns: quarterTurns ?? this.quarterTurns,
      flipH: flipH ?? this.flipH,
      flipV: flipV ?? this.flipV,
      locked: locked ?? this.locked,
    );
  }

  /// Largest centred rect of [ratio] that fits a [source]-shaped frame.
  static Rect fitAspect(double ratio, Size source) {
    final double sourceRatio = source.width / source.height;
    double w = 1;
    double h = 1;
    if (ratio > sourceRatio) {
      h = sourceRatio / ratio;
    } else {
      w = ratio / sourceRatio;
    }
    return Rect.fromCenter(center: const Offset(0.5, 0.5), width: w, height: h);
  }
}

// ---------------------------------------------------------------------------
// Text
// ---------------------------------------------------------------------------

@immutable
class FontChoice {
  const FontChoice(this.id, this.label, this.family, this.weight);

  final String id;
  final String label;

  /// `null` uses the platform font.
  final String? family;
  final FontWeight weight;

  static const FontChoice system = FontChoice('system', 'System Bold', null, FontWeight.w800);
  static const List<FontChoice> all = <FontChoice>[
    system,
    FontChoice('montserrat', 'Montserrat Bold', 'Montserrat', FontWeight.w700),
    FontChoice('playfair', 'Playfair Bold', 'PlayfairDisplay', FontWeight.w700),
    FontChoice('oswald', 'Oswald Medium', 'Oswald', FontWeight.w500),
    FontChoice('caveat', 'Caveat Bold', 'Caveat', FontWeight.w700),
  ];

  static FontChoice byId(String id) =>
      all.firstWhere((FontChoice f) => f.id == id, orElse: () => system);
}

enum TextAlignChoice { left, center, right, justify }

@immutable
class TextOverlay {
  const TextOverlay({
    required this.id,
    required this.text,
    this.center = const Offset(0.5, 0.5),
    this.sizeFactor = 0.12,
    this.widthFactor = 0.8,
    this.rotation = 0,
    this.color = const Color(0xFFFFFFFF),
    this.fontId = 'montserrat',
    this.align = TextAlignChoice.center,
    this.bold = true,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.shadow = true,
    this.letterSpacing = 0.12,
    this.appearFromMs = 0,
    this.appearToMs,
  });

  final String id;
  final String text;

  /// Normalised centre inside the output canvas.
  final Offset center;

  /// Font size as a fraction of canvas height.
  final double sizeFactor;

  /// Wrapping width as a fraction of canvas width.
  final double widthFactor;
  final double rotation;
  final Color color;
  final String fontId;
  final TextAlignChoice align;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;
  final bool shadow;

  /// Tracking, as a fraction of the font size (0.12 = the design's wide caps).
  final double letterSpacing;

  /// Visibility window inside the GIF, in source milliseconds.
  final int appearFromMs;
  final int? appearToMs;

  FontChoice get font => FontChoice.byId(fontId);

  bool visibleAt(int timeMs, int totalMs) {
    final int to = appearToMs ?? totalMs;
    return timeMs >= appearFromMs && timeMs <= to;
  }

  TextOverlay copyWith({
    String? text,
    Offset? center,
    double? sizeFactor,
    double? widthFactor,
    double? rotation,
    Color? color,
    String? fontId,
    TextAlignChoice? align,
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strike,
    bool? shadow,
    double? letterSpacing,
    int? appearFromMs,
    int? appearToMs,
    bool clearAppearTo = false,
  }) {
    return TextOverlay(
      id: id,
      text: text ?? this.text,
      center: center ?? this.center,
      sizeFactor: sizeFactor ?? this.sizeFactor,
      widthFactor: widthFactor ?? this.widthFactor,
      rotation: rotation ?? this.rotation,
      color: color ?? this.color,
      fontId: fontId ?? this.fontId,
      align: align ?? this.align,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      strike: strike ?? this.strike,
      shadow: shadow ?? this.shadow,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      appearFromMs: appearFromMs ?? this.appearFromMs,
      appearToMs: clearAppearTo ? null : (appearToMs ?? this.appearToMs),
    );
  }
}

// ---------------------------------------------------------------------------
// Speed / effects / output
// ---------------------------------------------------------------------------

@immutable
class SpeedSettings {
  const SpeedSettings({this.factor = 1});

  final double factor;

  SpeedSettings copyWith({double? factor}) => SpeedSettings(factor: factor ?? this.factor);

  static const List<double> presets = <double>[0.5, 0.75, 1, 1.5, 2];
}

enum EffectCategory { looks, color, vintage, blur, light }

@immutable
class EffectPreset {
  const EffectPreset({
    required this.id,
    required this.label,
    required this.category,
    this.matrix,
    this.blurSigma = 0,
  });

  final String id;
  final String label;
  final EffectCategory category;

  /// 4x5 colour matrix in the 0–255 translation space used by [ColorFilter].
  final List<double>? matrix;
  final double blurSigma;

  bool get isOriginal => id == 'original';

  static const List<double> identity = <double>[
    1, 0, 0, 0, 0, //
    0, 1, 0, 0, 0, //
    0, 0, 1, 0, 0, //
    0, 0, 0, 1, 0, //
  ];

  static List<double> _saturation(double s) {
    const double lr = 0.213;
    const double lg = 0.715;
    const double lb = 0.072;
    return <double>[
      lr + (1 - lr) * s, lg * (1 - s), lb * (1 - s), 0, 0, //
      lr * (1 - s), lg + (1 - lg) * s, lb * (1 - s), 0, 0, //
      lr * (1 - s), lg * (1 - s), lb + (1 - lb) * s, 0, 0, //
      0, 0, 0, 1, 0, //
    ];
  }

  static List<double> _tone({
    double r = 1,
    double g = 1,
    double b = 1,
    double lift = 0,
    double contrast = 1,
  }) {
    final double t = 127.5 * (1 - contrast) + lift;
    return <double>[
      r * contrast, 0, 0, 0, t, //
      0, g * contrast, 0, 0, t, //
      0, 0, b * contrast, 0, t, //
      0, 0, 0, 1, 0, //
    ];
  }

  static List<double> _combine(List<double> a, List<double> b) {
    // b applied after a.
    final List<double> out = List<double>.filled(20, 0);
    for (int row = 0; row < 4; row++) {
      for (int col = 0; col < 5; col++) {
        double sum = 0;
        for (int k = 0; k < 4; k++) {
          sum += b[row * 5 + k] * a[k * 5 + col];
        }
        if (col == 4) sum += b[row * 5 + 4];
        out[row * 5 + col] = sum;
      }
    }
    return out;
  }

  static final List<EffectPreset> all = <EffectPreset>[
    const EffectPreset(id: 'original', label: 'Original', category: EffectCategory.looks),
    EffectPreset(id: 'bw', label: 'B&W', category: EffectCategory.looks, matrix: _saturation(0)),
    EffectPreset(
      id: 'noir',
      label: 'Noir',
      category: EffectCategory.looks,
      matrix: _combine(_saturation(0), _tone(contrast: 1.32, lift: -8)),
    ),
    EffectPreset(
      id: 'warm',
      label: 'Warm',
      category: EffectCategory.color,
      matrix: _tone(r: 1.12, g: 1.02, b: 0.9, lift: 4),
    ),
    EffectPreset(
      id: 'cool',
      label: 'Cool',
      category: EffectCategory.color,
      matrix: _tone(r: 0.9, g: 1, b: 1.16, lift: 2),
    ),
    EffectPreset(
      id: 'vivid',
      label: 'Vivid',
      category: EffectCategory.color,
      matrix: _combine(_saturation(1.4), _tone(contrast: 1.08)),
    ),
    EffectPreset(
      id: 'muted',
      label: 'Muted',
      category: EffectCategory.color,
      matrix: _saturation(0.62),
    ),
    EffectPreset(
      id: 'sepia',
      label: 'Sepia',
      category: EffectCategory.vintage,
      matrix: const <double>[
        0.393, 0.769, 0.189, 0, 0, //
        0.349, 0.686, 0.168, 0, 0, //
        0.272, 0.534, 0.131, 0, 0, //
        0, 0, 0, 1, 0, //
      ],
    ),
    EffectPreset(
      id: 'vintage',
      label: 'Vintage',
      category: EffectCategory.vintage,
      matrix: _combine(_saturation(0.75), _tone(r: 1.06, b: 0.94, lift: 16, contrast: 0.92)),
    ),
    EffectPreset(
      id: 'film',
      label: 'Film',
      category: EffectCategory.vintage,
      matrix: _combine(_saturation(0.9), _tone(r: 1.02, g: 1.03, lift: 10, contrast: 1.1)),
    ),
    const EffectPreset(id: 'soft', label: 'Soft', category: EffectCategory.blur, blurSigma: 1.6),
    EffectPreset(
      id: 'dreamy',
      label: 'Dreamy',
      category: EffectCategory.blur,
      blurSigma: 3.2,
      matrix: _tone(lift: 12, contrast: 0.96),
    ),
    EffectPreset(
      id: 'bright',
      label: 'Bright',
      category: EffectCategory.light,
      matrix: _tone(lift: 20, contrast: 1.04),
    ),
    EffectPreset(
      id: 'glow',
      label: 'Glow',
      category: EffectCategory.light,
      blurSigma: 1.1,
      matrix: _tone(lift: 16, contrast: 1.02),
    ),
    EffectPreset(
      id: 'fade',
      label: 'Fade',
      category: EffectCategory.light,
      matrix: _tone(lift: 26, contrast: 0.86),
    ),
  ];

  static EffectPreset byId(String id) =>
      all.firstWhere((EffectPreset e) => e.id == id, orElse: () => all.first);
}

@immutable
class EffectSettings {
  const EffectSettings({this.presetId = 'original', this.intensity = 0.6});

  final String presetId;
  final double intensity;

  EffectPreset get preset => EffectPreset.byId(presetId);

  /// Colour filter for the current preset, dialled back by [intensity].
  ColorFilter? get colorFilter {
    final List<double>? target = preset.matrix;
    if (target == null || intensity <= 0) return null;
    final List<double> blended = List<double>.generate(
      20,
      (int i) => EffectPreset.identity[i] + (target[i] - EffectPreset.identity[i]) * intensity,
      growable: false,
    );
    return ColorFilter.matrix(blended);
  }

  double get blurSigma => preset.blurSigma * intensity;

  EffectSettings copyWith({String? presetId, double? intensity}) =>
      EffectSettings(presetId: presetId ?? this.presetId, intensity: intensity ?? this.intensity);
}

enum LoopMode { forever, once, three }

@immutable
class CanvasFit {
  const CanvasFit(this.id, this.label, this.ratio);

  final String id;
  final String label;
  final double? ratio;

  static const CanvasFit asIs = CanvasFit('asis', 'As is', null);
  static const List<CanvasFit> all = <CanvasFit>[
    asIs,
    CanvasFit('1:1', '1:1', 1),
    CanvasFit('4:5', '4:5', 4 / 5),
    CanvasFit('16:9', '16:9', 16 / 9),
    CanvasFit('9:16', '9:16', 9 / 16),
  ];

  static CanvasFit byId(String id) =>
      all.firstWhere((CanvasFit c) => c.id == id, orElse: () => asIs);
}

@immutable
class OutputSettings {
  const OutputSettings({
    this.maxEdge = 480,
    this.colors = 256,
    this.loop = LoopMode.forever,
    this.canvasFitId = 'asis',
    this.background = const Color(0xFF000000),
    this.watermark = false,
    this.watermarkText = defaultWatermark,
  });

  final int maxEdge;
  final int colors;
  final LoopMode loop;
  final String canvasFitId;
  final Color background;
  final bool watermark;

  /// What the watermark actually says. Users can replace it with their own
  /// handle, studio name or anything else.
  final String watermarkText;

  static const String defaultWatermark = 'EZGIF';

  /// Trimmed, length-capped text, falling back to the default when blank.
  String get resolvedWatermarkText {
    final String clean = watermarkText.trim();
    if (clean.isEmpty) return defaultWatermark;
    return clean.length <= watermarkMaxLength
        ? clean
        : clean.substring(0, watermarkMaxLength);
  }

  static const int watermarkMaxLength = 28;

  CanvasFit get canvasFit => CanvasFit.byId(canvasFitId);

  int get repeatCount => switch (loop) {
    LoopMode.forever => 0,
    LoopMode.once => 1,
    LoopMode.three => 3,
  };

  static const List<int> edgePresets = <int>[240, 360, 480, 720];
  static const List<int> colorPresets = <int>[256, 128, 64, 32];

  OutputSettings copyWith({
    int? maxEdge,
    int? colors,
    LoopMode? loop,
    String? canvasFitId,
    Color? background,
    bool? watermark,
    String? watermarkText,
  }) {
    return OutputSettings(
      maxEdge: maxEdge ?? this.maxEdge,
      colors: colors ?? this.colors,
      loop: loop ?? this.loop,
      canvasFitId: canvasFitId ?? this.canvasFitId,
      background: background ?? this.background,
      watermark: watermark ?? this.watermark,
      watermarkText: watermarkText ?? this.watermarkText,
    );
  }
}

/// Caps a size so its longest edge is at most [maxEdge]. Never upscales — a
/// GIF should not be inflated past the pixels it actually has.
Size fitWithin(Size size, int maxEdge) {
  final double longest = math.max(size.width, size.height);
  if (longest <= 0 || longest <= maxEdge) {
    return Size(size.width.roundToDouble(), size.height.roundToDouble());
  }
  final double scale = maxEdge / longest;
  return Size(
    math.max(1, (size.width * scale).roundToDouble()),
    math.max(1, (size.height * scale).roundToDouble()),
  );
}
