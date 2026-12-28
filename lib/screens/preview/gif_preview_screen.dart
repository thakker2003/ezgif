import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/media/media_gateway.dart';
import '../../models/recent_gif.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/premium_route.dart';
import '../../widgets/pressable_scale.dart';
import '../create/create_flow.dart';

/// Where a GIF from Recent opens: the finished animation, looping, with the
/// editor one deliberate tap away.
///
/// Tapping a project used to drop straight into the editor, which made it
/// impossible to just look at something you had already made.
class GifPreviewScreen extends StatefulWidget {
  const GifPreviewScreen({super.key, required this.project});

  final RecentGif project;

  static Future<void> show(BuildContext context, RecentGif project) {
    return Navigator.of(context).push(
      PremiumPageRoute<void>(builder: (_) => GifPreviewScreen(project: project)),
    );
  }

  @override
  State<GifPreviewScreen> createState() => _GifPreviewScreenState();
}

class _GifPreviewScreenState extends State<GifPreviewScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  final MediaGateway _media = const MediaGateway();
  int _bytes = 0;

  @override
  void initState() {
    super.initState();
    _sizeOnDisk();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (AppFeedback.motionReduced(context)) {
        _entrance.value = 1;
      } else {
        _entrance.forward();
      }
    });
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  void _sizeOnDisk() {
    final String? path = widget.project.filePath;
    if (path == null) return;
    final File file = File(path);
    if (file.existsSync()) setState(() => _bytes = file.lengthSync());
  }

  String get _readableSize {
    if (_bytes <= 0) return '—';
    if (_bytes < 1024) return '$_bytes B';
    if (_bytes < 1024 * 1024) return '${(_bytes / 1024).toStringAsFixed(0)} KB';
    return '${(_bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _edit() async {
    final String? path = widget.project.filePath;
    if (path == null) return;
    AppFeedback.select();
    await CreateFlow.reopen(context, path, widget.project.title);
  }

  Future<void> _share() async {
    final String? path = widget.project.filePath;
    if (path == null) return;
    try {
      await _media.share(path);
    } on MediaException catch (error) {
      if (mounted) AppFeedback.toast(context, error.message, icon: Icons.info_outline_rounded);
    }
  }

  /// Fades and lifts a child into place on its own slice of the entrance.
  Widget _enter({required double begin, required double end, required Widget child}) {
    final Animation<double> a = CurvedAnimation(
      parent: _entrance,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: a,
      builder: (BuildContext context, Widget? inner) => Opacity(
        opacity: a.value,
        child: Transform.translate(offset: Offset(0, 14 * (1 - a.value)), child: inner),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? path = widget.project.filePath;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _enter(begin: 0, end: 0.5, child: _Header(title: widget.project.title, onShare: _share)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: _enter(
                  begin: 0.1,
                  end: 0.75,
                  child: Center(
                    child: _Stage(path: path),
                  ),
                ),
              ),
            ),
            _enter(
              begin: 0.25,
              end: 0.9,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: _Facts(
                  duration: widget.project.duration,
                  size: _readableSize,
                  date: widget.project.dateLabel,
                ),
              ),
            ),
            _enter(
              begin: 0.4,
              end: 1,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                child: _EditButton(onTap: _edit),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage({required this.path});

  final String? path;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.hero),
        boxShadow: AppShadows.hero,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.hero),
        child: ColoredBox(
          color: Colors.black,
          child: path == null
              ? const AspectRatio(
                  aspectRatio: 1,
                  child: Center(
                    child: Icon(Icons.gif_box_outlined, size: 48, color: AppColors.textTertiary),
                  ),
                )
              : Image.file(
                  File(path!),
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
                      const AspectRatio(
                        aspectRatio: 1,
                        child: Center(
                          child: Text(
                            'That file is no longer on disk',
                            style: TextStyle(color: AppColors.textTertiary, fontSize: 13.5),
                          ),
                        ),
                      ),
                ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onShare});

  final String title;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: <Widget>[
          PressableScale(
            onTap: () => Navigator.of(context).maybePop(),
            pressedScale: 0.9,
            child: const SizedBox(
              width: 56,
              height: 52,
              child: Center(
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 19,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
              ),
            ),
          ),
          PressableScale(
            onTap: onShare,
            pressedScale: 0.9,
            child: const SizedBox(
              width: 56,
              height: 52,
              child: Center(
                child: Icon(Icons.ios_share_rounded, size: 20, color: AppColors.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.duration, required this.size, required this.date});

  final String duration;
  final String size;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: AppDecorations.card(radius: 16),
      child: Row(
        children: <Widget>[
          Expanded(child: _Fact(label: 'Length', value: duration)),
          const _FactDivider(),
          Expanded(child: _Fact(label: 'Size', value: size)),
          const _FactDivider(),
          Expanded(child: _Fact(label: 'Made', value: date)),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: AppColors.textTertiary, fontSize: 12)),
      ],
    );
  }
}

class _FactDivider extends StatelessWidget {
  const _FactDivider();

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: AppColors.divider, child: SizedBox(width: 1, height: 30));
}

class _EditButton extends StatelessWidget {
  const _EditButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.97,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: <Color>[AppColors.accentBright, AppColors.accent],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppShadows.accentGlow(0.34),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.tune_rounded, size: 19, color: Colors.white),
            SizedBox(width: 10),
            Text(
              'Edit GIF',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
