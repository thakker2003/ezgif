import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/pressable_scale.dart';
import '../editor/widgets/panel_kit.dart';

/// Shared chrome for the three "Create GIF" build screens: a preview on top,
/// options in a panel, one primary action, and a blocking progress overlay
/// while frames are being pulled out of the source.
class CreateShell extends StatelessWidget {
  const CreateShell({
    super.key,
    required this.title,
    required this.preview,
    required this.optionsTitle,
    required this.options,
    required this.actionLabel,
    required this.onAction,
    this.busy = false,
    this.busyLabel = 'Preparing frames…',
    this.note,
  });

  final String title;
  final Widget preview;
  final String optionsTitle;
  final List<Widget> options;
  final String actionLabel;
  final VoidCallback onAction;
  final bool busy;
  final String busyLabel;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: <Widget>[
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  height: 52,
                  child: Row(
                    children: <Widget>[
                      PressableScale(
                        onTap: () => Navigator.of(context).maybePop(),
                        pressedScale: 0.9,
                        child: Container(
                          width: 36,
                          height: 36,
                          margin: const EdgeInsets.only(left: 14),
                          decoration: BoxDecoration(
                            color: AppColors.control,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            title,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 50),
                    ],
                  ),
                ),
                if (note != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: AppColors.accentWash,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: AppColors.accentEdge),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: AppColors.accentBright,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              note!,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12.5,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: preview,
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
                  child: PanelShell(
                    title: optionsTitle,
                    footer: PanelPrimaryButton(
                      label: actionLabel,
                      icon: Icons.auto_awesome_rounded,
                      onTap: () {
                        AppFeedback.select();
                        onAction();
                      },
                    ),
                    children: options,
                  ),
                ),
              ],
            ),
          ),
          IgnorePointer(
            ignoring: !busy,
            child: AnimatedOpacity(
              opacity: busy ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              child: ColoredBox(
                color: const Color(0xE60A0C10),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const SizedBox(
                        width: 34,
                        height: 34,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          valueColor: AlwaysStoppedAnimation<Color>(AppColors.accentBright),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        busyLabel,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
