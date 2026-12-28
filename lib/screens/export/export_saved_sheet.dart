import 'package:flutter/material.dart';

import '../../core/gif/gif_exporter.dart';
import '../../core/media/media_gateway.dart';
import '../../theme/app_theme.dart';
import '../editor/widgets/panel_kit.dart';

/// What a subscriber gets at the end of an export, in place of the paywall:
/// confirmation that the GIF is in Photos, and what was written.
class ExportSavedSheet extends StatelessWidget {
  const ExportSavedSheet({super.key, required this.result});

  final GifExportResult result;

  static Future<void> show(BuildContext context, GifExportResult result) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.sheet,
      barrierColor: const Color(0xCC000000),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.86),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (BuildContext context) => ExportSavedSheet(result: result),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: const Color(0x2EFFFFFF),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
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
              'Saved to Photos',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${result.readableSize} · ${result.frameCount} frames · '
              '${result.size.width.round()} × ${result.size.height.round()}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                Expanded(
                  child: PanelSecondaryButton(
                    label: 'Share',
                    onTap: () => const MediaGateway().share(result.path),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PanelPrimaryButton(
                    label: 'Done',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
