import 'package:flutter/material.dart';

import '../../../core/gif/edit_state.dart';
import '../../../core/gif/gif_document.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/app_feedback.dart';
import '../editor_controller.dart';
import '../widgets/gif_stage.dart';
import '../widgets/panel_kit.dart';

class EffectsPanel extends StatefulWidget {
  const EffectsPanel({super.key, required this.controller});

  final EditorController controller;

  @override
  State<EffectsPanel> createState() => _EffectsPanelState();
}

class _EffectsPanelState extends State<EffectsPanel> {
  EffectCategory? _category;

  @override
  Widget build(BuildContext context) {
    final EditorController c = widget.controller;
    final EffectSettings effect = c.document.effect;
    final List<EffectPreset> presets = <EffectPreset>[
      for (final EffectPreset preset in EffectPreset.all)
        if (_category == null || preset.category == _category || preset.isOriginal) preset,
    ];

    return PanelShell(
      title: 'Effects',
      children: <Widget>[
        PanelChipRow<EffectCategory?>(
          values: <EffectCategory?>[null, ...EffectCategory.values],
          dense: true,
          labelOf: (EffectCategory? value) => value == null
              ? 'All'
              : switch (value) {
                  EffectCategory.looks => 'Looks',
                  EffectCategory.color => 'Color',
                  EffectCategory.vintage => 'Vintage',
                  EffectCategory.blur => 'Blur',
                  EffectCategory.light => 'Light',
                },
          isSelected: (EffectCategory? value) => value == _category,
          onSelect: (EffectCategory? value) => setState(() => _category = value),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: presets.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (BuildContext context, int index) {
              final EffectPreset preset = presets[index];
              return _EffectTile(
                preset: preset,
                document: c.document,
                frameIndex: c.displayFrame,
                intensity: effect.intensity,
                selected: preset.id == effect.presetId,
                onTap: () {
                  AppFeedback.select();
                  c.setEffect(effect.copyWith(presetId: preset.id));
                },
              );
            },
          ),
        ),
        PanelLabel(
          'Intensity',
          trailing: Text(
            '${(effect.intensity * 100).round()}%',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        PanelSlider(
          value: effect.intensity,
          min: 0,
          max: 1,
          onChanged: (double value) =>
              c.setEffect(effect.copyWith(intensity: value), history: false),
          onChangeEnd: (double value) => c.setEffect(effect.copyWith(intensity: value)),
        ),
        if (effect.preset.isOriginal)
          const PanelHelper('Pick a look above, then dial it back with Intensity.'),
      ],
    );
  }
}

class _EffectTile extends StatelessWidget {
  const _EffectTile({
    required this.preset,
    required this.document,
    required this.frameIndex,
    required this.intensity,
    required this.selected,
    required this.onTap,
  });

  final EffectPreset preset;
  final GifDocument document;
  final int frameIndex;
  final double intensity;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The swatch is the real frame with the real filter — no canned artwork.
    final GifDocument preview = document.copyWith(
      effect: EffectSettings(presetId: preset.id, intensity: intensity),
      output: document.output.copyWith(canvasFitId: 'asis'),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 58,
        child: Column(
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? AppColors.accentBright : AppColors.border,
                  width: selected ? 1.8 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: CustomPaint(
                  painter: DocumentFramePainter(
                    document: preview,
                    frameIndex: frameIndex,
                    withText: false,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              preset.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? AppColors.accentBright : AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
