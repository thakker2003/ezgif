import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/gif/edit_state.dart';
import '../../core/gif/gif_composer.dart';
import '../../core/gif/gif_document.dart';
import '../../core/gif/gif_exporter.dart';
import '../../core/media/media_gateway.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../export/export_pipeline.dart';
import 'widgets/editor_chrome.dart';
import 'widgets/panel_kit.dart';

enum _Stage { ready, working, done, failed }

/// How the user chose to leave the export sheet.
@immutable
class ExportChoice {
  /// Save to Photos — the encode itself happens on the loading screen, so the
  /// sheet closes straight away and hands the job over.
  const ExportChoice.saveToPhotos() : result = null;

  /// Share — rendered in the sheet, because the system share sheet has to come
  /// up over it rather than over a full-screen loader.
  const ExportChoice.shared(GifExportResult this.result);

  final GifExportResult? result;

  bool get isSaveToPhotos => result == null;
}

/// Picks how the GIF leaves the app. Sharing renders here; saving to Photos is
/// handed to the loading screen.
class ExportSheet extends StatefulWidget {
  const ExportSheet({super.key, required this.document});

  final GifDocument document;

  static Future<ExportChoice?> show(BuildContext context, GifDocument document) {
    return showModalBottomSheet<ExportChoice>(
      context: context,
      isDismissible: true,
      enableDrag: true,
      isScrollControlled: true,
      backgroundColor: AppColors.sheet,
      barrierColor: const Color(0xCC000000),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.86),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (BuildContext context) => ExportSheet(document: document),
    );
  }

  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  final MediaGateway _media = const MediaGateway();
  _Stage _stage = _Stage.ready;
  double _progress = 0;
  String? _error;
  GifExportResult? _result;

  /// Closes the sheet so the loading screen can take over the encode.
  void _saveToPhotos() {
    AppFeedback.tap();
    Navigator.of(context).pop(const ExportChoice.saveToPhotos());
  }

  Future<void> _share() async {
    setState(() {
      _stage = _Stage.working;
      _progress = 0;
      _error = null;
    });
    try {
      final GifExportResult result = await ExportPipeline.run(
        widget.document,
        saveToPhotos: false,
        onProgress: (double value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      if (!mounted) return;
      AppFeedback.select();
      setState(() {
        _result = result;
        _stage = _Stage.done;
      });
    } catch (error) {
      if (!mounted) return;
      AppFeedback.warn();
      setState(() {
        _stage = _Stage.failed;
        _error = error is MediaException ? error.message : 'Export failed: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ComposedLayout box = GifComposer.layout(widget.document);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        // The sheet has to stay inside the viewport on short screens, so the
        // content scrolls rather than pushing the buttons off the bottom.
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0x2EFFFFFF),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (Widget child, Animation<double> animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.05),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: switch (_stage) {
                  _Stage.ready => _ready(box),
                  _Stage.working => _working(),
                  _Stage.done => _done(),
                  _Stage.failed => _failed(),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ready(ComposedLayout box) {
    final GifDocument doc = widget.document;
    return Column(
      key: const ValueKey<String>('ready'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Text(
          'Export GIF',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(doc.name, style: const TextStyle(color: AppColors.textSecondary, fontSize: 14)),
        const SizedBox(height: 16),
        _SummaryGrid(
          rows: <(String, String)>[
            ('Size', '${box.canvas.width.round()} × ${box.canvas.height.round()}'),
            ('Frames', '${doc.frames.length}'),
            ('Duration', formatClock(doc.outputDurationMs)),
            ('Colours', '${doc.output.colors}'),
            (
              'Loop',
              switch (doc.output.loop) {
                LoopMode.forever => 'Forever',
                LoopMode.once => 'Once',
                LoopMode.three => '3 times',
              },
            ),
            ('Speed', '${doc.speed.factor.toStringAsFixed(2)}x'),
          ],
        ),
        const SizedBox(height: 18),
        PanelPrimaryButton(
          label: 'Save to Photos',
          icon: Icons.download_rounded,
          onTap: _saveToPhotos,
        ),
        const SizedBox(height: 10),
        PanelSecondaryButton(label: 'Share…', onTap: _share),
      ],
    );
  }

  Widget _working() {
    return Column(
      key: const ValueKey<String>('working'),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 74,
          height: 74,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              SizedBox(
                width: 74,
                height: 74,
                child: CircularProgressIndicator(
                  value: math.max(0.03, _progress),
                  strokeWidth: 5,
                  backgroundColor: AppColors.control,
                  valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accentBright),
                ),
              ),
              Text(
                '${(_progress * 100).round()}%',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          _progress < 0.55 ? 'Rendering frames…' : 'Encoding the GIF…',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Quantising colours frame by frame — this is the real encode.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textTertiary, fontSize: 12.5, height: 1.35),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _done() {
    final GifExportResult result = _result!;
    return Column(
      key: const ValueKey<String>('done'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Center(
          child: Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: AppColors.accentWash,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.accentEdge),
            ),
            child: const Icon(Icons.check_rounded, size: 32, color: AppColors.accentBright),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'GIF ready',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${result.readableSize} · ${result.frameCount} frames · '
          '${result.size.width.round()} × ${result.size.height.round()}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
        ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: PanelSecondaryButton(label: 'Share', onTap: () => _media.share(result.path)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PanelPrimaryButton(
                label: 'Done',
                onTap: () => Navigator.of(context).pop(ExportChoice.shared(result)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _failed() {
    return Column(
      key: const ValueKey<String>('failed'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Center(child: Icon(Icons.error_outline_rounded, size: 40, color: Color(0xFFFF6B6B))),
        const SizedBox(height: 14),
        Text(
          _error ?? 'Export failed',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 15, height: 1.35),
        ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: PanelSecondaryButton(label: 'Close', onTap: () => Navigator.of(context).pop()),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PanelPrimaryButton(label: 'Try again', onTap: _share),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.control,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          for (final (String, String) row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: <Widget>[
                  Text(row.$1, style: const TextStyle(color: AppColors.textTertiary, fontSize: 13)),
                  const Spacer(),
                  Text(
                    row.$2,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
