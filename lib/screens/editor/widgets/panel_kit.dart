import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../../utils/app_feedback.dart';
import '../../../widgets/pressable_scale.dart';

/// Chrome shared by every tool panel: grabber, title, padded content and an
/// optional pinned footer.
class PanelShell extends StatelessWidget {
  const PanelShell({super.key, required this.title, required this.children, this.footer});

  final String title;
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 8, bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0x2EFFFFFF),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
          if (footer != null)
            Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), child: footer),
        ],
      ),
    );
  }
}

class PanelLabel extends StatelessWidget {
  const PanelLabel(this.text, {super.key, this.trailing, this.top = 14});

  final String text;
  final Widget? trailing;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 8),
      child: Row(
        children: <Widget>[
          Text(
            text,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
            ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

class PanelHelper extends StatelessWidget {
  const PanelHelper(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.textTertiary,
          fontSize: 12.5,
          height: 1.3,
          letterSpacing: -0.1,
        ),
      ),
    );
  }
}

/// Small pill used for aspect ratios, speeds and effect categories.
class PanelChip extends StatelessWidget {
  const PanelChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dense = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.94,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.symmetric(horizontal: dense ? 12 : 14, vertical: dense ? 7 : 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentWash : AppColors.control,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? AppColors.accentEdge : AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.accentBright : AppColors.textSecondary,
            fontSize: dense ? 12.5 : 13.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
      ),
    );
  }
}

class PanelChipRow<T> extends StatelessWidget {
  const PanelChipRow({
    super.key,
    required this.values,
    required this.labelOf,
    required this.isSelected,
    required this.onSelect,
    this.dense = false,
  });

  final List<T> values;
  final String Function(T) labelOf;
  final bool Function(T) isSelected;
  final ValueChanged<T> onSelect;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: <Widget>[
          for (int i = 0; i < values.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            PanelChip(
              label: labelOf(values[i]),
              selected: isSelected(values[i]),
              dense: dense,
              onTap: () => onSelect(values[i]),
            ),
          ],
        ],
      ),
    );
  }
}

/// Square-ish action tile (Add Frame, Duplicate, Rotate …).
class PanelTile extends StatelessWidget {
  const PanelTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final Color tint = !enabled
        ? AppColors.textTertiary
        : selected
        ? AppColors.accentBright
        : AppColors.textPrimary;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: PressableScale(
        onTap: enabled ? onTap : () {},
        haptic: enabled,
        pressedScale: 0.95,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.accentWash : AppColors.control,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppColors.accentEdge : AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 19, color: tint),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tint,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact icon-only control.
class PanelIconButton extends StatelessWidget {
  const PanelIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.selected = false,
    this.size = 38,
    this.iconSize = 18,
    this.child,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool selected;
  final double size;
  final double iconSize;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.92,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: selected ? AppColors.accentWash : AppColors.control,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? AppColors.accentEdge : AppColors.border),
        ),
        child: Center(
          child:
              child ??
              Icon(
                icon,
                size: iconSize,
                color: selected ? AppColors.accentBright : AppColors.textPrimary,
              ),
        ),
      ),
    );
  }
}

/// Slider with the app's purple track plus optional end labels and a value
/// pill on the right.
class PanelSlider extends StatelessWidget {
  const PanelSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onChangeEnd,
    this.divisions,
    this.leftLabel,
    this.rightLabel,
    this.valueLabel,
    this.leading,
    this.trailing,
  });

  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final int? divisions;
  final String? leftLabel;
  final String? rightLabel;
  final String? valueLabel;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final Widget slider = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 4,
        activeTrackColor: AppColors.accent,
        inactiveTrackColor: const Color(0x1FFFFFFF),
        thumbColor: Colors.white,
        overlayColor: AppColors.accentWash,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8.5),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
        tickMarkShape: SliderTickMarkShape.noTickMark,
        showValueIndicator: ShowValueIndicator.never,
        padding: EdgeInsets.zero,
      ),
      child: Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: divisions,
        onChanged: (double next) {
          onChanged(next);
        },
        onChangeEnd: onChangeEnd,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            if (leading != null) ...<Widget>[leading!, const SizedBox(width: 10)],
            Expanded(child: SizedBox(height: 34, child: slider)),
            if (trailing != null) ...<Widget>[const SizedBox(width: 10), trailing!],
            if (valueLabel != null) ...<Widget>[
              const SizedBox(width: 10),
              _ValuePill(label: valueLabel!),
            ],
          ],
        ),
        if (leftLabel != null || rightLabel != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(leftLabel ?? '', style: _endLabel),
                Text(rightLabel ?? '', style: _endLabel),
              ],
            ),
          ),
      ],
    );
  }

  static const TextStyle _endLabel = TextStyle(
    color: AppColors.textTertiary,
    fontSize: 11.5,
    letterSpacing: -0.1,
  );
}

class _ValuePill extends StatelessWidget {
  const _ValuePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 62),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.control,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
        ),
      ),
    );
  }
}

class PanelValuePill extends StatelessWidget {
  const PanelValuePill({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => _ValuePill(label: label);
}

class PanelToggleRow extends StatelessWidget {
  const PanelToggleRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: AppColors.textTertiary,
                    fontSize: 12.5,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Switch.adaptive(
          value: value,
          activeTrackColor: AppColors.accent,
          onChanged: (bool next) {
            AppFeedback.select();
            onChanged(next);
          },
        ),
      ],
    );
  }
}

class PanelPrimaryButton extends StatelessWidget {
  const PanelPrimaryButton({super.key, required this.label, required this.onTap, this.icon});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.97,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: <Color>[AppColors.accentBright, AppColors.accent]),
          borderRadius: BorderRadius.circular(12),
          boxShadow: AppShadows.accentGlow(0.28),
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 17, color: Colors.white),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PanelSecondaryButton extends StatelessWidget {
  const PanelSecondaryButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.97,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: AppColors.control,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ),
    );
  }
}
