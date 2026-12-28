import 'dart:io';

import 'package:flutter/material.dart';

import '../data/home_content.dart';
import '../data/project_store.dart';
import '../models/quick_tool.dart';
import '../models/recent_gif.dart';
import '../theme/app_theme.dart';
import '../utils/app_feedback.dart';
import 'tool_icons.dart';

/// Modal sheets shared across the app.
abstract final class AppSheets {
  static Future<T?> _show<T>(BuildContext context, Widget child) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.sheet,
      barrierColor: const Color(0xB3000000),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (BuildContext context) => child,
    );
  }

  /// Sources for "Choose GIF" — both rows open the real system pickers.
  static Future<void> chooseGif(
    BuildContext context, {
    required VoidCallback onLibrary,
    required VoidCallback onFiles,
    required ValueChanged<RecentGif> onProject,
  }) {
    final List<RecentGif> projects = ProjectStore.projects.value;
    return _show<void>(
      context,
      _SheetBody(
        title: 'Choose a GIF',
        subtitle: 'Pick something to open in the editor.',
        children: <Widget>[
          SheetRow(
            icon: Icons.photo_library_outlined,
            title: 'Photo Library',
            subtitle: 'GIFs and photos from your library',
            onTap: () {
              Navigator.of(context).pop();
              onLibrary();
            },
          ),
          SheetRow(
            icon: Icons.folder_open_outlined,
            title: 'Files',
            subtitle: 'Import from iCloud Drive',
            onTap: () {
              Navigator.of(context).pop();
              onFiles();
            },
          ),
          if (projects.isNotEmpty)
            SheetRow(
              thumbnail: projects.first.filePath,
              title: 'Your GIFs',
              subtitle: '${projects.length} made in EZGIF',
              onTap: () {
                Navigator.of(context).pop();
                onProject(projects.first);
              },
            ),
        ],
      ),
    );
  }

  /// Every tool, each one landing in the editor on the matching panel.
  static Future<void> allTools(BuildContext context, ValueChanged<QuickTool> onTool) {
    return _show<void>(
      context,
      _SheetBody(
        title: 'All tools',
        subtitle: 'Pick a tool and choose a GIF to run it on.',
        children: <Widget>[
          for (final QuickTool tool in HomeContent.allTools)
            SheetRow(
              painter: tool.icon,
              title: tool.title,
              subtitle: tool.subtitle,
              onTap: () {
                Navigator.of(context).pop();
                onTool(tool);
              },
            ),
        ],
      ),
    );
  }

  /// Long-press / overflow actions on a project. Every one is real.
  static Future<void> recentActions(
    BuildContext context,
    RecentGif gif, {
    required VoidCallback onEdit,
    required VoidCallback onShare,
    required VoidCallback onDuplicate,
    required VoidCallback onRename,
    required VoidCallback onDelete,
  }) {
    return _show<void>(
      context,
      _SheetBody(
        title: gif.title,
        subtitle: '${gif.dateLabel} · ${gif.duration}',
        children: <Widget>[
          SheetRow(
            icon: Icons.tune_rounded,
            title: 'Edit',
            chevron: false,
            onTap: () {
              Navigator.of(context).pop();
              onEdit();
            },
          ),
          SheetRow(
            icon: Icons.ios_share_rounded,
            title: 'Share',
            chevron: false,
            onTap: () {
              Navigator.of(context).pop();
              onShare();
            },
          ),
          SheetRow(
            icon: Icons.copy_all_outlined,
            title: 'Duplicate',
            chevron: false,
            onTap: () {
              Navigator.of(context).pop();
              onDuplicate();
            },
          ),
          SheetRow(
            icon: Icons.drive_file_rename_outline_rounded,
            title: 'Rename',
            chevron: false,
            onTap: () {
              Navigator.of(context).pop();
              onRename();
            },
          ),
          SheetRow(
            icon: Icons.delete_outline_rounded,
            title: 'Delete',
            destructive: true,
            chevron: false,
            onTap: () {
              Navigator.of(context).pop();
              AppFeedback.warn();
              onDelete();
            },
          ),
        ],
      ),
    );
  }

  /// Every GIF made in the app.
  static Future<void> allRecent(BuildContext context, {required ValueChanged<RecentGif> onOpen}) {
    final List<RecentGif> projects = ProjectStore.projects.value;
    return _show<void>(
      context,
      _SheetBody(
        title: 'Your GIFs',
        subtitle: projects.isEmpty
            ? 'Nothing here yet — make one from the cards above.'
            : '${projects.length} made in EZGIF.',
        children: <Widget>[
          for (final RecentGif gif in projects)
            SheetRow(
              thumbnail: gif.filePath,
              title: gif.title,
              subtitle: '${gif.dateLabel} · ${gif.duration}',
              onTap: () {
                Navigator.of(context).pop();
                onOpen(gif);
              },
            ),
          if (projects.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 20),
              child: Text(
                'Exported GIFs land here automatically, ready to reopen and edit.',
                style: TextStyle(color: AppColors.textTertiary, fontSize: 13.5, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.title, required this.children, this.subtitle});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 2, 22, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ],
      ),
    );
  }
}

/// One row inside a sheet: leading glyph or thumbnail, title, optional
/// subtitle, optional chevron.
class SheetRow extends StatelessWidget {
  const SheetRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.painter,
    this.thumbnail,
    this.onTap,
    this.destructive = false,
    this.chevron = true,
    this.accent = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final ToolIcon? painter;

  /// File path of a GIF to show as the leading thumbnail.
  final String? thumbnail;
  final VoidCallback? onTap;
  final bool destructive;
  final bool chevron;
  final bool accent;

  static const Color _destructive = Color(0xFFFF453A);

  @override
  Widget build(BuildContext context) {
    final Color titleColor = destructive
        ? _destructive
        : accent
        ? AppColors.accentBright
        : AppColors.textPrimary;
    final bool hasLeading = thumbnail != null || icon != null || painter != null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              AppFeedback.tap();
              onTap!.call();
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          children: <Widget>[
            if (thumbnail != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: GifThumbnail(path: thumbnail!, size: 38),
              )
            else if (icon != null || painter != null)
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0x0FFFFFFF),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: Center(
                  child: icon != null
                      ? Icon(
                          icon,
                          size: 18,
                          color: destructive ? _destructive : AppColors.accentBright,
                        )
                      : CustomPaint(
                          size: const Size.square(19),
                          painter: ToolIconPainter(
                            icon: painter!,
                            t: 0,
                            color: AppColors.accentBright,
                          ),
                        ),
                ),
              ),
            if (hasLeading) const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (chevron && onTap != null)
              const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}

/// Small square preview of a GIF file (animates on its own).
class GifThumbnail extends StatelessWidget {
  const GifThumbnail({super.key, required this.path, required this.size});

  final String path;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.file(
      File(path),
      width: size,
      height: size,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Container(
        width: size,
        height: size,
        color: AppColors.control,
        child: const Icon(Icons.gif_box_outlined, size: 18, color: AppColors.textTertiary),
      ),
    );
  }
}
