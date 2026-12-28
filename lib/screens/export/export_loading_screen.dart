import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/gif/gif_document.dart';
import '../../core/gif/gif_exporter.dart';
import '../../core/media/media_gateway.dart';
import '../../core/paywall/paywalls.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../utils/app_settings.dart';
import '../../widgets/premium_route.dart';
import '../settings/premium_sheet.dart';
import 'export_pipeline.dart';
import 'export_saved_sheet.dart';

/// What the screen finished with.
class _Outcome {
  const _Outcome.done(GifExportResult this.result) : error = null;
  const _Outcome.failed(String this.error) : result = null;

  final GifExportResult? result;
  final String? error;
}

/// Where "Save to Photos" lands: the GIF is encoded and written to Photos here,
/// looping in the preview as soon as it exists, and the screen holds for
/// [minimumHold] before handing over — to the saved confirmation for a
/// subscriber, to the paywall for everyone else.
class ExportLoadingScreen extends StatefulWidget {
  const ExportLoadingScreen({
    super.key,
    required this.document,
    this.minimumHold = defaultHold,
  });

  final GifDocument document;

  /// Total time the screen stays up, even when the encode finishes sooner.
  final Duration minimumHold;

  static const Duration defaultHold = Duration(seconds: 20);

  /// Runs the save, then shows whichever ending the user's plan earns.
  /// Returns the exported GIF, or null if it failed or the user backed out.
  static Future<GifExportResult?> run(
    BuildContext context,
    GifDocument document, {
    Duration minimumHold = defaultHold,
  }) async {
    final _Outcome? outcome = await Navigator.of(context).push<_Outcome>(
      PremiumPageRoute<_Outcome>(
        builder: (_) => ExportLoadingScreen(document: document, minimumHold: minimumHold),
      ),
    );
    if (outcome == null || !context.mounted) return null;

    final String? error = outcome.error;
    if (error != null) {
      AppFeedback.toast(context, error, icon: Icons.error_outline_rounded);
      return null;
    }

    final GifExportResult result = outcome.result!;
    if (AppSettings.isPremium.value) {
      await ExportSavedSheet.show(context, result);
    } else {
      await Paywalls.present(
        context,
        placement: Placements.exportCompleted,
        fallback: PremiumCampaign.postExport,
        // Audience filters on the dashboard can target any of these.
        params: <String, Object>{
          'gif_frames': result.frameCount,
          'gif_bytes': result.byteLength,
          'gif_duration_ms': result.durationMs,
          'gif_width': result.size.width.round(),
          'gif_height': result.size.height.round(),
          'origin': document.origin.name,
          'watermark': document.output.watermark,
        },
      );
    }
    return result;
  }

  @override
  State<ExportLoadingScreen> createState() => _ExportLoadingScreenState();
}

class _ExportLoadingScreenState extends State<ExportLoadingScreen>
    with SingleTickerProviderStateMixin {
  /// The encode owns the first slice of the bar; the hold fills the rest.
  static const double _encodeShare = 0.6;

  late final AnimationController _hold = AnimationController(vsync: this);
  final Stopwatch _elapsed = Stopwatch()..start();

  double _encodeProgress = 0;
  GifExportResult? _result;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _work();
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  Future<void> _work() async {
    try {
      final GifExportResult result = await ExportPipeline.run(
        widget.document,
        saveToPhotos: true,
        onProgress: (double value) {
          if (mounted) setState(() => _encodeProgress = value);
        },
      );
      if (!mounted) return;
      AppFeedback.select();
      setState(() => _result = result);
      _startHold();
    } on Object catch (error) {
      if (!mounted) return;
      AppFeedback.warn();
      _finish(
        _Outcome.failed(
          error is MediaException ? error.message : 'Export failed: $error',
        ),
      );
    }
  }

  /// Runs out whatever is left of the hold, so a fast encode still gets the
  /// full screen and a slow one is not padded on top of the time it took.
  void _startHold() {
    final Duration remaining = widget.minimumHold - _elapsed.elapsed;
    if (remaining <= Duration.zero) {
      _finish(_Outcome.done(_result!));
      return;
    }
    _hold
      ..duration = remaining
      ..forward().whenCompleteOrCancel(() {
        if (mounted && !_leaving) _finish(_Outcome.done(_result!));
      });
  }

  void _finish(_Outcome outcome) {
    if (_leaving || !mounted) return;
    _leaving = true;
    Navigator.of(context).pop(outcome);
  }

  double get _barValue => _result == null
      ? _encodeProgress * _encodeShare
      : _encodeShare + (1 - _encodeShare) * _hold.value;

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    // The preview is the hero of the screen but must never crowd out the
    // progress block underneath it on a short phone.
    final double preview = (screen.width - 56).clamp(180.0, screen.height * 0.46);
    final GifExportResult? result = _result;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: <Widget>[
              const Spacer(flex: 2),
              const _Wordmark(),
              const SizedBox(height: 10),
              const Text(
                'TURN MOMENTS INTO GIFS',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 2.6,
                ),
              ),
              const Spacer(flex: 2),
              _Preview(path: result?.path, size: preview),
              const Spacer(flex: 2),
              Text(
                result == null
                    ? 'Rendering your GIF…'
                    : 'Preparing your GIF experience…',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 18),
              AnimatedBuilder(
                animation: _hold,
                builder: (BuildContext context, _) => _ProgressBar(value: _barValue),
              ),
              const SizedBox(height: 12),
              Text(
                result == null
                    ? 'Quantising colours frame by frame.'
                    : 'Saved to Photos. This will only take a moment.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
              ),
              const Spacer(flex: 3),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(Icons.workspace_premium_outlined, size: 18, color: AppColors.accentBright),
                  SizedBox(width: 9),
                  Text(
                    'Premium tools are loading',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        const Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: 'EZ'),
              TextSpan(
                text: 'GIF',
                style: TextStyle(color: AppColors.accentBright),
              ),
            ],
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 38,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              height: 1.1,
            ),
          ),
        ),
        const Positioned(
          right: -16,
          top: -4,
          child: Icon(Icons.auto_awesome, size: 15, color: AppColors.accentBright),
        ),
      ],
    );
  }
}

/// The exported GIF, looping. Flutter decodes animated GIFs itself, so the file
/// on disk is all this needs. Before the encode lands there is nothing to show,
/// so the frame sits empty rather than faking a preview.
class _Preview extends StatelessWidget {
  const _Preview({required this.path, required this.size});

  final String? path;
  final double size;

  @override
  Widget build(BuildContext context) {
    final String? file = path;
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.hero),
          boxShadow: AppShadows.hero,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.hero),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ColoredBox(
                color: AppColors.card,
                child: file == null
                    ? const Center(
                        child: SizedBox(
                          width: 30,
                          height: 30,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            valueColor: AlwaysStoppedAnimation<Color>(AppColors.accentBright),
                          ),
                        ),
                      )
                    : Image.file(
                        File(file),
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
                            const Center(
                              child: Icon(
                                Icons.gif_box_outlined,
                                size: 44,
                                color: AppColors.textTertiary,
                              ),
                            ),
                      ),
              ),
              if (file != null)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.glass,
                      borderRadius: BorderRadius.circular(AppRadius.badge),
                    ),
                    child: const Text(
                      'GIF',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 7,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0x1FFFFFFF),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          FractionallySizedBox(
            widthFactor: value.clamp(0.04, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[AppColors.accent, AppColors.accentBright],
                ),
                borderRadius: BorderRadius.circular(4),
                boxShadow: AppShadows.accentGlow(0.45),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
