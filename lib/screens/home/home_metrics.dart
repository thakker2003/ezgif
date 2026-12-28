import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Resolved pixel geometry for the Home screen.
///
/// Home never scrolls, so the layout is solved once per build against the real
/// available height: every gap and row height below is a final value, and each
/// card lays its artwork out in an `Expanded` so a shorter row simply crops the
/// image instead of overflowing.
///
/// The preferred values are calibrated against the design at 430 x 932pt
/// (iPhone 15 Pro Max). Narrower or shorter devices squeeze in a fixed order of
/// priority: whitespace first, then the hero, then the card rows — so the
/// hierarchy of the screen survives even on an iPhone SE.
@immutable
class HomeMetrics {
  const HomeMetrics({
    required this.hPad,
    required this.gutter,
    required this.colW,
    required this.headerH,
    required this.heroH,
    required this.createRowH,
    required this.toolRowH,
    required this.recentRowH,
    required this.headingH,
    required this.gapHeaderHero,
    required this.gapHeroCreate,
    required this.gapHeadingRow,
    required this.gapCreateTools,
    required this.gapToolsRecent,
    required this.bottomPad,
    required this.fontScale,
    required this.tight,
  });

  final double hPad;
  final double gutter;

  /// Width of one column in the three-across rows.
  final double colW;

  final double headerH;
  final double heroH;
  final double createRowH;
  final double toolRowH;
  final double recentRowH;
  final double headingH;

  final double gapHeaderHero;
  final double gapHeroCreate;
  final double gapHeadingRow;
  final double gapCreateTools;
  final double gapToolsRecent;
  final double bottomPad;

  /// Mild type down-scale for short screens; never below 0.86.
  final double fontScale;

  /// True when the device forced the layout to compress noticeably.
  final bool tight;

  double _sp(double size) => size * fontScale;

  // ---------------------------------------------------------------- type scale
  double get titleSize => _sp(26.5).clamp(22.0, 28.0);
  double get sectionSize => _sp(19).clamp(16.5, 20.0);
  double get seeAllSize => _sp(14.5).clamp(12.5, 15.5);
  double get heroTitleSize => (_sp(32) * (colW / 120.7).clamp(0.82, 1.06)).clamp(24.0, 34.0);
  double get heroBodySize => _sp(14).clamp(12.0, 15.0);
  double get cardTitleSize => _sp(14.5).clamp(12.5, 15.5);
  double get cardSubSize => _sp(12.8).clamp(11.0, 13.5);
  double get toolTitleSize => _sp(14.2).clamp(12.0, 15.0);
  double get toolSubSize => _sp(11.8).clamp(10.5, 12.8);
  double get badgeSize => _sp(10).clamp(9.0, 10.5);

  /// Height of the two-line label under a Create / Recent card.
  double get cardTextH => cardTitleSize * 1.15 + 1 + cardSubSize * 1.2 + 1;

  /// Height of the title + subtitle block inside a quick tool card.
  double get toolTextH => toolTitleSize * 1.15 + 2 + toolSubSize * 1.2 + 1;

  double get cardInset => tight ? 7 : 8;
  double get cardLabelGap => tight ? 6 : 8;
  double get recentLabelGap => tight ? 7 : 9;
  double get toolPadV => tight ? 9 : 12;
  double get toolGap => tight ? 7 : 10;

  /// Sized from what is left over, so the tool card can never overflow.
  double get toolIconSize => (toolRowH - toolPadV * 2 - toolGap - toolTextH).clamp(17.0, 30.0);

  // ------------------------------------------------------------- hero details
  double get heroPadTop => tight ? 15 : 19;
  double get heroPadLeft => tight ? 17 : 21;
  double get heroPadRight => tight ? 10 : 12;
  double get heroPadBottom => tight ? 14 : 17;
  double get heroCtaSize => (heroH * 0.213).clamp(38.0, 48.0);
  double get timelineH => (heroH * 0.175).clamp(26.0, 38.0);

  static HomeMetrics resolve(BoxConstraints c) {
    final double w = c.maxWidth;
    // One pixel of slack keeps rounding from tripping a RenderFlex overflow.
    final double availH = c.maxHeight - 1;

    final double hPad = w < 360 ? 16 : (w >= 420 ? 20 : 18);
    final double gutter = w < 360 ? 10 : (w >= 420 ? 14 : 12);
    final double colW = (w - hPad * 2 - gutter * 2) / 3;

    const double headerH = 40;
    const double headingH = 27;
    const double bottomPad = 8;

    // 0 header→hero, 1 hero→"Create GIF", 2 heading→row (used three times),
    // 3 create row→"Quick Tools", 5 tools row→"Recent".
    final List<double> gaps = <double>[18, 20, 6, 33, 6, 28, 6];
    final double gapsPref = gaps.reduce((double a, double b) => a + b);

    /// Text metrics depend on the type scale, which depends on how tight the
    /// screen is — so measure with a probe, then solve.
    HomeMetrics probe(double fontScale, bool tight) => HomeMetrics(
      hPad: hPad,
      gutter: gutter,
      colW: colW,
      headerH: headerH,
      heroH: 0,
      createRowH: 0,
      toolRowH: 0,
      recentRowH: 0,
      headingH: headingH,
      gapHeaderHero: 0,
      gapHeroCreate: 0,
      gapHeadingRow: 0,
      gapCreateTools: 0,
      gapToolsRecent: 0,
      bottomPad: bottomPad,
      fontScale: fontScale,
      tight: tight,
    );

    HomeMetrics p = probe(1, false);
    double createPref =
        p.cardInset * 2 + (colW - p.cardInset * 2) / 1.28 + p.cardLabelGap + p.cardTextH;
    double toolPref = math.min(98, colW * 0.80);
    double recentPref = colW / 1.14 + p.recentLabelGap + p.cardTextH;
    final double heroPref = (202 * w / 430).clamp(150.0, 232.0);

    final double fixed = headerH + headingH * 3 + bottomPad;
    final double required = fixed + heroPref + createPref + toolPref + recentPref + gapsPref;

    // Type shrinks a little on short screens, never below 86%.
    final double density = (availH / required).clamp(0.7, 1.15);
    final double fontScale = density >= 1
        ? 1.0
        : (0.86 + 0.14 * ((density - 0.7) / 0.3)).clamp(0.86, 1.0);
    final bool tight = density < 1;

    // Re-measure with the final type scale and take the floors from it: a card
    // may never be shorter than its own label plus a sliver of artwork.
    p = probe(fontScale, tight);
    createPref = p.cardInset * 2 + (colW - p.cardInset * 2) / 1.28 + p.cardLabelGap + p.cardTextH;
    recentPref = colW / 1.14 + p.recentLabelGap + p.cardTextH;
    final double createMin = p.cardInset * 2 + 26 + p.cardLabelGap + p.cardTextH;
    final double toolMin = p.toolPadV * 2 + 17 + p.toolGap + p.toolTextH;
    final double recentMin = 30 + p.recentLabelGap + p.cardTextH;
    const double heroMin = 120;

    double hero = heroPref;
    double create = createPref;
    double tool = toolPref;
    double recent = recentPref;
    double gapScale = 1;
    double slack = availH - required;

    if (slack >= 0) {
      // Tall screen: a touch more hero presence, then let the gaps breathe.
      final double toHero = math.min(slack, 14);
      hero += toHero;
      slack -= toHero;
      gapScale = 1 + math.min(slack, gapsPref * 0.35) / gapsPref;
    } else {
      double deficit = -slack;

      // 1. Whitespace first: down to 55% of the designed gaps.
      final double fromGaps = math.min(deficit, gapsPref * 0.45);
      gapScale = 1 - fromGaps / gapsPref;
      deficit -= fromGaps;

      // 2. Then split what is left between the hero and the card rows, so a
      // short screen keeps both a dominant hero and visible artwork.
      if (deficit > 0) {
        final double heroHead = math.max(0, hero - math.max(heroMin, hero * 0.62));
        final double fromHero = math.min(heroHead, deficit * 0.5);
        hero -= fromHero;
        deficit -= fromHero;
      }
      if (deficit > 0) {
        final double head = (create - createMin) + (tool - toolMin) + (recent - recentMin);
        if (head > 0) {
          final double take = math.min(deficit, head);
          create -= (create - createMin) / head * take;
          tool -= (tool - toolMin) / head * take;
          recent -= (recent - recentMin) / head * take;
          deficit -= take;
        }
      }

      // 3. Anything still outstanding comes off the hero.
      if (deficit > 0) {
        hero = math.max(60, hero - deficit);
      }
    }

    return HomeMetrics(
      hPad: hPad,
      gutter: gutter,
      colW: colW,
      headerH: headerH,
      heroH: hero,
      createRowH: create,
      toolRowH: tool,
      recentRowH: recent,
      headingH: headingH,
      gapHeaderHero: gaps[0] * gapScale,
      gapHeroCreate: gaps[1] * gapScale,
      gapHeadingRow: gaps[2] * gapScale,
      gapCreateTools: gaps[3] * gapScale,
      gapToolsRecent: gaps[5] * gapScale,
      bottomPad: bottomPad,
      fontScale: fontScale,
      tight: tight,
    );
  }
}
