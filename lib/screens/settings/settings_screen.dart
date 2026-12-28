import 'package:flutter/cupertino.dart' show CupertinoSheetRoute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/media/media_gateway.dart';
import '../../core/paywall/paywalls.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../utils/app_settings.dart';
import '../../widgets/app_sheets.dart';
import '../../widgets/pressable_scale.dart';
import 'premium_sheet.dart';

/// Where EZGIF's policy documents live. Hosted rather than hardcoded, so the
/// reviewed wording can change without shipping a build.
abstract final class LegalLinks {
  static const String privacy =
      'https://docs.google.com/document/d/1kp3vG5Z_ExN37QuKvv1TxlaCch6YQmmmNf5rKeygdWU/edit?usp=sharing';
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.scrollController});

  /// Supplied by [CupertinoSheetRoute] so scrolling the list to the top keeps
  /// pulling the sheet down instead of dead-ending.
  final ScrollController? scrollController;

  static const String supportEmail = 'support@decentsoftwares.in';

  /// Presented as an iOS sheet — it slides up over Home and the screen behind
  /// it scales back, rather than replacing it outright.
  static Future<void> show(BuildContext context) {
    return Navigator.of(context, rootNavigator: true).push(
      CupertinoSheetRoute<void>(
        scrollableBuilder: (_, ScrollController controller) =>
            SettingsScreen(scrollController: controller),
      ),
    );
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  static const MediaGateway _gateway = MediaGateway();

  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void initState() {
    super.initState();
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

  Future<void> _contact() async {
    const String email = SettingsScreen.supportEmail;
    final bool opened = await _gateway.openUrl('mailto:$email?subject=EZGIF%20support');
    if (opened || !mounted) return;
    await Clipboard.setData(const ClipboardData(text: email));
    if (!mounted) return;
    AppFeedback.toast(
      context,
      'No mail app set up — $email copied',
      icon: Icons.content_copy_rounded,
    );
  }

  Future<void> _open(String url) async {
    final bool opened = await _gateway.openUrl(url);
    if (opened || !mounted) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    AppFeedback.toast(
      context,
      'Could not open the link — copied instead',
      icon: Icons.content_copy_rounded,
    );
  }

  /// Fades and lifts one section into place on its own slice of the entrance.
  Widget _enter(int index, Widget child) {
    final double begin = (index * 0.09).clamp(0.0, 0.5);
    final Animation<double> a = CurvedAnimation(
      parent: _entrance,
      curve: Interval(begin, (begin + 0.5).clamp(0.0, 1.0), curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: a,
      builder: (BuildContext context, Widget? inner) => Opacity(
        opacity: a.value,
        child: Transform.translate(offset: Offset(0, 16 * (1 - a.value)), child: inner),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const _Header(),
            Expanded(
              child: ListView(
                controller: widget.scrollController,
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                children: <Widget>[
                  _enter(
                    0,
                    _PremiumBanner(
                      onTap: () => Paywalls.present(
                        context,
                        placement: Placements.settingsUpgradeTapped,
                        fallback: PremiumCampaign.settings,
                        params: const <String, Object>{'source': 'settings'},
                      ),
                    ),
                  ),
                  _enter(1, const _GroupLabel('Support')),
                  _enter(
                    2,
                    _Group(
                      children: <Widget>[
                        SheetRow(
                          icon: Icons.mail_outline_rounded,
                          title: 'Contact Us',
                          subtitle: SettingsScreen.supportEmail,
                          onTap: _contact,
                        ),
                        const _Divider(),
                        SheetRow(
                          icon: Icons.shield_outlined,
                          title: 'Privacy Policy',
                          onTap: () => _open(LegalLinks.privacy),
                        ),
                      ],
                    ),
                  ),
                  _enter(3, const _GroupLabel('About')),
                  _enter(
                    4,
                    const _Group(
                      children: <Widget>[
                        SheetRow(
                          icon: Icons.info_outline_rounded,
                          title: 'Version',
                          subtitle: '1.0.0 (1)',
                          chevron: false,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PremiumBanner extends StatelessWidget {
  const _PremiumBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppSettings.isPremium,
      builder: (BuildContext context, bool active, _) {
        final Widget card = _card(active);
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          // Nothing to sell a subscriber, so the banner stops being a button.
          child: active ? card : PressableScale(onTap: onTap, pressedScale: 0.98, child: card),
        );
      },
    );
  }

  Widget _card(bool active) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF2A1B4D), Color(0xFF171B22)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.accentEdge),
        boxShadow: AppShadows.accentGlow(active ? 0.22 : 0.16),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: AppShadows.accentGlow(0.3),
            ),
            child: Icon(
              active ? Icons.workspace_premium_rounded : Icons.auto_awesome_rounded,
              size: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  active ? 'Premium is active' : 'Upgrade to Premium',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  active
                      ? 'Every tool unlocked, no watermark'
                      : 'Unlimited exports, no watermark',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
          Icon(
            active ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
            size: active ? 20 : 22,
            color: AppColors.accentBright,
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Stack(
        children: <Widget>[
          const Center(
            child: Text(
              'Settings',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: PressableScale(
              onTap: () => Navigator.of(context).maybePop(),
              pressedScale: 0.9,
              child: const SizedBox(
                width: 56,
                height: 52,
                child: Center(
                  child: Icon(Icons.close_rounded, size: 22, color: AppColors.textPrimary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 22, bottom: 8),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: AppColors.textTertiary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: AppDecorations.card(radius: 18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: children),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(left: 70),
      child: ColoredBox(
        color: AppColors.divider,
        child: SizedBox(height: 1, width: double.infinity),
      ),
    );
  }
}
