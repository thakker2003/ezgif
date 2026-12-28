import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/gif/gif_document.dart';
import '../../core/gif/gif_exporter.dart';
import '../../core/gif/gif_frame.dart';
import '../../core/media/media_gateway.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/pressable_scale.dart';
import 'editor_controller.dart';
import '../export/export_loading_screen.dart';
import 'export_sheet.dart';
import 'panels/crop_panel.dart';
import 'panels/effects_panel.dart';
import 'panels/frames_panel.dart';
import 'panels/more_panel.dart' show MorePanel;
import 'panels/speed_panel.dart';
import 'panels/text_panel.dart';
import 'widgets/editor_chrome.dart';
import 'widgets/gif_stage.dart';

/// The full GIF editor: preview, filmstrip, six tools and a real export.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.document, this.initialTool, this.initialMoreOption});

  final GifDocument document;

  /// Opens straight onto a tool — used by the Quick Tools and by tests.
  final EditorTool? initialTool;

  /// Opens one of the More options expanded (Compress, Resize, Loop …).
  final MoreTool? initialMoreOption;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> with SingleTickerProviderStateMixin {
  late final EditorController _controller = EditorController(
    document: widget.document,
    vsync: this,
  );
  final MediaGateway _media = const MediaGateway();
  bool _noteVisible = true;

  @override
  void initState() {
    super.initState();
    final EditorTool? tool = widget.initialTool;
    if (tool != null) _controller.selectTool(tool);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addFrames() async {
    _controller.pause();
    try {
      final List<PickedMedia> picked = await _media.pick(
        source: PickSource.library,
        kind: MediaKind.image,
        limit: 10,
      );
      if (picked.isEmpty || !mounted) return;
      final List<GifFrame> frames = await FrameLoader.fromStills(
        picked.map((PickedMedia m) => m.path).toList(),
        durationMs: 100,
        canvas: _controller.document.sourceSize,
      );
      if (!mounted) return;
      _controller.addFrames(frames);
      AppFeedback.select();
    } on MediaException catch (error) {
      if (mounted) AppFeedback.toast(context, error.message, icon: Icons.info_outline_rounded);
    }
  }

  Future<void> _rename() async {
    final TextEditingController field = TextEditingController(text: _controller.document.name);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: AppColors.sheet,
        title: const Text('Rename GIF', style: TextStyle(fontSize: 17)),
        content: TextField(
          controller: field,
          autofocus: true,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(
            hintText: 'File name',
            hintStyle: TextStyle(color: AppColors.textTertiary),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(field.text),
            child: const Text('Save', style: TextStyle(color: AppColors.accentBright)),
          ),
        ],
      ),
    );
    field.dispose();
    if (name != null && name.trim().isNotEmpty) _controller.rename(name);
  }

  Future<void> _export() async {
    _controller.pause();
    final ExportChoice? choice = await ExportSheet.show(context, _controller.document);
    if (choice == null || !mounted) return;

    // Saving to Photos runs on the loading screen, which ends on the saved
    // confirmation or the paywall depending on the user's plan.
    final GifExportResult? result = choice.isSaveToPhotos
        ? await ExportLoadingScreen.run(context, _controller.document)
        : choice.result;
    if (result == null || !mounted) return;
    Navigator.of(context).pop(result);
  }

  void _fullscreen() {
    _controller.play();
    showGeneralDialog<void>(
      context: context,
      barrierColor: const Color(0xF20A0C10),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (BuildContext context, _, _) => const SizedBox.shrink(),
      transitionBuilder: (BuildContext context, Animation<double> animation, _, _) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(
              begin: 0.94,
              end: 1,
            ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ListenableBuilder(
                    listenable: _controller,
                    builder: (BuildContext context, _) => GifStage(controller: _controller),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _back() async {
    if (!_controller.dirty) {
      Navigator.of(context).pop();
      return;
    }
    final bool? leave = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: AppColors.sheet,
        title: const Text('Leave editor?', style: TextStyle(fontSize: 17)),
        content: const Text(
          'Your edits have not been exported yet.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard', style: TextStyle(color: Color(0xFFFF453A))),
          ),
        ],
      ),
    );
    if ((leave ?? false) && mounted) Navigator.of(context).pop();
  }

  Widget _panel(EditorController c) {
    return switch (c.tool) {
      EditorTool.frames => FramesPanel(
        key: const ValueKey<String>('frames'),
        controller: c,
        onAddFrame: _addFrames,
      ),
      EditorTool.crop => CropPanel(
        key: const ValueKey<String>('crop'),
        controller: c,
        onApply: () => c.selectTool(EditorTool.frames),
      ),
      EditorTool.text => TextPanel(key: const ValueKey<String>('text'), controller: c),
      EditorTool.speed => SpeedPanel(key: const ValueKey<String>('speed'), controller: c),
      EditorTool.effects => EffectsPanel(key: const ValueKey<String>('effects'), controller: c),
      EditorTool.more => MorePanel(
        key: const ValueKey<String>('more'),
        controller: c,
        initialOpen: widget.initialMoreOption,
        onUnavailable: (String message) =>
            AppFeedback.toast(context, message, icon: Icons.auto_awesome_outlined),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final double height = MediaQuery.sizeOf(context).height;
    final double panelMax = math.min(370, height * 0.47);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (BuildContext context, _) {
            final EditorController c = _controller;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: EditorHeader(
                    controller: c,
                    onBack: _back,
                    onRename: _rename,
                    onExport: _export,
                  ),
                ),
                if (c.document.note != null && _noteVisible)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
                    child: _NoteBanner(
                      message: c.document.note!,
                      onDismiss: () => setState(() => _noteVisible = false),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                    child: GifStage(controller: c, onFullscreen: _fullscreen),
                  ),
                ),
                // Playback stays reachable from every tool, not just Frames.
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  child: PlaybackBar(controller: c),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  child: FrameStrip(controller: c, onAddFrame: _addFrames),
                ),
                ToolTabBar(controller: c),
                AnimatedSize(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: panelMax),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (Widget child, Animation<double> animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.06),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: <Widget>[...previous, ?current],
                      ),
                      child: _panel(c),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NoteBanner extends StatelessWidget {
  const _NoteBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
      decoration: BoxDecoration(
        color: AppColors.accentWash,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.accentEdge),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.accentBright),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12.5,
                height: 1.3,
                letterSpacing: -0.1,
              ),
            ),
          ),
          PressableScale(
            onTap: onDismiss,
            pressedScale: 0.9,
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(Icons.close_rounded, size: 15, color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
