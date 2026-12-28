import 'package:flutter/material.dart';

import '../../../core/gif/edit_state.dart';
import '../../../theme/app_theme.dart';
import '../editor_controller.dart';
import '../widgets/editor_chrome.dart';
import '../widgets/panel_kit.dart';

class SpeedPanel extends StatelessWidget {
  const SpeedPanel({super.key, required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final double factor = controller.document.speed.factor;
    final bool isPreset = SpeedSettings.presets.contains(factor);

    return PanelShell(
      title: 'Speed',
      children: <Widget>[
        PanelChipRow<double>(
          values: <double>[...SpeedSettings.presets, -1],
          labelOf: (double value) => value < 0
              ? 'Custom'
              : (value == value.roundToDouble() ? '${value.round()}x' : '${value}x'),
          isSelected: (double value) => value < 0 ? !isPreset : value == factor,
          onSelect: (double value) {
            if (value < 0) return;
            controller.setSpeed(value);
          },
        ),
        const PanelLabel('Speed'),
        PanelSlider(
          value: factor,
          min: 0.25,
          max: 3,
          leftLabel: 'Slower',
          rightLabel: 'Faster',
          valueLabel: '${factor.toStringAsFixed(2)}x',
          onChanged: (double value) => controller.setSpeed(value, history: false),
          onChangeEnd: controller.setSpeed,
        ),
        const PanelLabel('Duration'),
        Row(
          children: <Widget>[
            Expanded(
              child: _DurationBlock(
                label: 'Original',
                value: formatClock(controller.document.sourceDurationMs),
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.textTertiary),
            Expanded(
              child: _DurationBlock(
                label: 'New',
                value: formatClock(controller.document.outputDurationMs),
                highlight: true,
              ),
            ),
          ],
        ),
        const PanelHelper('Changing speed will adjust the total duration of the GIF.'),
      ],
    );
  }
}

class _DurationBlock extends StatelessWidget {
  const _DurationBlock({required this.label, required this.value, this.highlight = false});

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textTertiary,
            fontSize: 12.5,
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: highlight ? AppColors.accentBright : AppColors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }
}
