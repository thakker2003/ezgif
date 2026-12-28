import 'package:flutter/material.dart';

import '../../../core/gif/edit_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/app_feedback.dart';
import '../editor_controller.dart';
import '../widgets/editor_chrome.dart';
import '../widgets/panel_kit.dart';

class TextPanel extends StatefulWidget {
  const TextPanel({super.key, required this.controller});

  final EditorController controller;

  @override
  State<TextPanel> createState() => _TextPanelState();
}

class _TextPanelState extends State<TextPanel> {
  final TextEditingController _field = TextEditingController();
  String? _boundId;
  bool _showSize = false;
  bool _showColors = false;

  static const List<Color> _palette = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFF111318),
    AppColors.accentBright,
    Color(0xFFFF4D6D),
    Color(0xFFFFD166),
    Color(0xFF3DDC97),
    Color(0xFF4CC9F0),
    Color(0xFFFF8FAB),
  ];

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _sync(TextOverlay? overlay) {
    if (overlay == null) {
      _boundId = null;
      return;
    }
    if (_boundId != overlay.id) {
      _boundId = overlay.id;
      _field.value = TextEditingValue(
        text: overlay.text,
        selection: TextSelection.collapsed(offset: overlay.text.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final EditorController c = widget.controller;
    final TextOverlay? overlay = c.selectedText;
    _sync(overlay);

    if (overlay == null) {
      return PanelShell(
        title: 'Text',
        children: <Widget>[
          const PanelHelper('Add a caption, then drag it anywhere on the frame.'),
          const SizedBox(height: 14),
          PanelPrimaryButton(label: 'Add text', icon: Icons.add_rounded, onTap: c.addText),
        ],
      );
    }

    final int total = c.durationMs;
    final int from = overlay.appearFromMs.clamp(0, total);
    final int to = (overlay.appearToMs ?? total).clamp(from, total);

    return PanelShell(
      title: 'Text',
      children: <Widget>[
        _Field(
          controller: _field,
          onChanged: (String value) => c.updateText(overlay.copyWith(text: value), history: false),
          onSubmitted: (String value) => c.updateText(overlay.copyWith(text: value)),
          onClear: () {
            _field.clear();
            c.updateText(overlay.copyWith(text: ''));
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            for (final TextAlignChoice align in TextAlignChoice.values) ...<Widget>[
              PanelIconButton(
                icon: switch (align) {
                  TextAlignChoice.left => Icons.format_align_left_rounded,
                  TextAlignChoice.center => Icons.format_align_center_rounded,
                  TextAlignChoice.right => Icons.format_align_right_rounded,
                  TextAlignChoice.justify => Icons.format_align_justify_rounded,
                },
                selected: overlay.align == align,
                size: 36,
                iconSize: 17,
                onTap: () => c.updateText(overlay.copyWith(align: align)),
              ),
              const SizedBox(width: 6),
            ],
            const Spacer(),
            PanelIconButton(
              icon: Icons.text_fields_rounded,
              selected: _showSize,
              size: 36,
              iconSize: 17,
              onTap: () => setState(() {
                _showSize = !_showSize;
                if (_showSize) _showColors = false;
              }),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() {
                _showColors = !_showColors;
                if (_showColors) _showSize = false;
              }),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: overlay.color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _showColors ? AppColors.accentBright : const Color(0x33FFFFFF),
                    width: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_showSize)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: PanelSlider(
                    value: overlay.sizeFactor,
                    min: 0.04,
                    max: 0.3,
                    valueLabel: '${(overlay.sizeFactor * 100).round()}%',
                    onChanged: (double value) =>
                        c.updateText(overlay.copyWith(sizeFactor: value), history: false),
                    onChangeEnd: (double value) =>
                        c.updateText(overlay.copyWith(sizeFactor: value)),
                  ),
                ),
              if (_showColors)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: <Widget>[
                      for (final Color color in _palette) ...<Widget>[
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            AppFeedback.select();
                            c.updateText(overlay.copyWith(color: color));
                          },
                          child: Container(
                            width: 27,
                            height: 27,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: overlay.color == color
                                    ? AppColors.accentBright
                                    : const Color(0x26FFFFFF),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
        PanelLabel(
          'Font',
          trailing: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _pickFont(context, c, overlay),
            child: Row(
              children: <Widget>[
                Text(
                  overlay.font.label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                    letterSpacing: -0.1,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textTertiary),
              ],
            ),
          ),
        ),
        Row(
          children: <Widget>[
            _StyleButton(
              label: 'B',
              weight: FontWeight.w800,
              selected: overlay.bold,
              onTap: () => c.updateText(overlay.copyWith(bold: !overlay.bold)),
            ),
            const SizedBox(width: 8),
            _StyleButton(
              label: 'I',
              italic: true,
              selected: overlay.italic,
              onTap: () => c.updateText(overlay.copyWith(italic: !overlay.italic)),
            ),
            const SizedBox(width: 8),
            _StyleButton(
              label: 'U',
              underline: true,
              selected: overlay.underline,
              onTap: () => c.updateText(overlay.copyWith(underline: !overlay.underline)),
            ),
            const SizedBox(width: 8),
            _StyleButton(
              label: 'S',
              strike: true,
              selected: overlay.strike,
              onTap: () => c.updateText(overlay.copyWith(strike: !overlay.strike)),
            ),
            const Spacer(),
            const Text(
              'Shadow',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(width: 6),
            Switch.adaptive(
              value: overlay.shadow,
              activeTrackColor: AppColors.accent,
              onChanged: (bool value) {
                AppFeedback.select();
                c.updateText(overlay.copyWith(shadow: value));
              },
            ),
          ],
        ),
        const PanelLabel('Appear'),
        Row(
          children: <Widget>[
            PanelValuePill(label: formatClock(from)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: AppColors.accent,
                    inactiveTrackColor: const Color(0x1FFFFFFF),
                    thumbColor: Colors.white,
                    overlayColor: AppColors.accentWash,
                    rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 8),
                    showValueIndicator: ShowValueIndicator.never,
                    padding: EdgeInsets.zero,
                  ),
                  child: RangeSlider(
                    values: RangeValues(from.toDouble(), to.toDouble()),
                    max: total.toDouble(),
                    onChanged: (RangeValues values) => c.updateText(
                      overlay.copyWith(
                        appearFromMs: values.start.round(),
                        appearToMs: values.end.round(),
                      ),
                      history: false,
                    ),
                    onChangeEnd: (RangeValues values) => c.updateText(
                      overlay.copyWith(
                        appearFromMs: values.start.round(),
                        appearToMs: values.end.round(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            PanelValuePill(label: formatClock(to)),
          ],
        ),
        const PanelHelper('Set when this text appears in the GIF.'),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: PanelSecondaryButton(
                label: 'Remove text',
                onTap: () => c.removeText(overlay.id),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PanelSecondaryButton(label: 'Add another', onTap: c.addText),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _pickFont(BuildContext context, EditorController c, TextOverlay overlay) async {
    AppFeedback.tap();
    final FontChoice? choice = await showModalBottomSheet<FontChoice>(
      context: context,
      backgroundColor: AppColors.sheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (BuildContext context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(height: 14),
            const Text(
              'Font',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            for (final FontChoice font in FontChoice.all)
              ListTile(
                onTap: () => Navigator.of(context).pop(font),
                title: Text(
                  font.label,
                  style: TextStyle(
                    color: font.id == overlay.fontId
                        ? AppColors.accentBright
                        : AppColors.textPrimary,
                    fontFamily: font.family,
                    fontWeight: font.weight,
                    fontSize: 17,
                  ),
                ),
                trailing: font.id == overlay.fontId
                    ? const Icon(Icons.check_rounded, color: AppColors.accentBright, size: 20)
                    : null,
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice != null) c.updateText(overlay.copyWith(fontId: choice.id));
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.control,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.only(left: 14, right: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.done,
              maxLines: 1,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'Your caption',
                hintStyle: TextStyle(color: AppColors.textTertiary, letterSpacing: 0),
                contentPadding: EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          IconButton(
            onPressed: onClear,
            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textTertiary),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _StyleButton extends StatelessWidget {
  const _StyleButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.weight = FontWeight.w600,
    this.italic = false,
    this.underline = false,
    this.strike = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final FontWeight weight;
  final bool italic;
  final bool underline;
  final bool strike;

  @override
  Widget build(BuildContext context) {
    return PanelIconButton(
      icon: Icons.abc,
      selected: selected,
      size: 36,
      onTap: onTap,
      child: Text(
        label,
        style: TextStyle(
          color: selected ? AppColors.accentBright : AppColors.textPrimary,
          fontSize: 15,
          fontWeight: weight,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          decoration: TextDecoration.combine(<TextDecoration>[
            if (underline) TextDecoration.underline,
            if (strike) TextDecoration.lineThrough,
          ]),
        ),
      ),
    );
  }
}
