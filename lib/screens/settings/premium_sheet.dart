import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/pressable_scale.dart';
import '../editor/widgets/panel_kit.dart';

/// Which pitch the paywall makes. The two placements are sold differently:
/// one lands on a GIF the user just finished, the other on a browsing user.
enum PremiumCampaign { postExport, settings }

/// Everything that changes between the two campaigns.
@immutable
class PremiumCopy {
  const PremiumCopy({
    required this.badge,
    required this.headline,
    required this.perks,
    required this.cta,
    required this.defaultPlan,
  });

  final String badge;
  final String headline;
  final List<(IconData, String, String)> perks;
  final String cta;

  /// 0 = monthly, 1 = yearly.
  final int defaultPlan;

  static const PremiumCopy postExport = PremiumCopy(
    badge: 'GIF READY',
    headline: 'Your GIF is saved.\nKeep them coming.',
    cta: 'Unlock Premium',
    // Leads with what the user just bumped into while exporting.
    perks: <(IconData, String, String)>[
      (Icons.branding_watermark_outlined, 'Export without the watermark', 'Or put your own mark on it'),
      (Icons.hd_outlined, 'Up to 720p output', 'Sharper frames, more colours'),
      (Icons.all_inclusive_rounded, 'Unlimited exports', 'No daily cap, no queue'),
      (Icons.bolt_rounded, 'Faster encoding', 'Priority rendering'),
    ],
    defaultPlan: 1,
  );

  static const PremiumCopy settings = PremiumCopy(
    badge: 'PREMIUM',
    headline: 'Everything EZGIF can do,\nwithout the limits.',
    cta: 'Continue',
    perks: <(IconData, String, String)>[
      (Icons.all_inclusive_rounded, 'Unlimited exports', 'No daily cap, no queue'),
      (Icons.branding_watermark_outlined, 'No watermark', 'Clean GIFs every time'),
      (Icons.hd_outlined, 'Up to 720p output', 'Sharper frames, more colours'),
      (Icons.bolt_rounded, 'Faster encoding', 'Priority rendering'),
    ],
    defaultPlan: 1,
  );

  static PremiumCopy of(PremiumCampaign campaign) => switch (campaign) {
    PremiumCampaign.postExport => postExport,
    PremiumCampaign.settings => settings,
  };
}

/// The Premium pitch. Billing is not connected, and the sheet says so instead
/// of pretending a purchase happened.
class PremiumSheet extends StatefulWidget {
  const PremiumSheet({super.key, this.campaign = PremiumCampaign.settings});

  final PremiumCampaign campaign;

  static Future<void> show(
    BuildContext context, {
    PremiumCampaign campaign = PremiumCampaign.settings,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.sheet,
      barrierColor: const Color(0xCC000000),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.86),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (BuildContext context) => PremiumSheet(campaign: campaign),
    );
  }

  @override
  State<PremiumSheet> createState() => _PremiumSheetState();
}

class _PremiumSheetState extends State<PremiumSheet> {
  late final PremiumCopy _copy = PremiumCopy.of(widget.campaign);
  late int _plan = _copy.defaultPlan;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: const Color(0x2EFFFFFF),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.accentWash,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.accentEdge),
                  ),
                  child: Text(
                    _copy.badge,
                    style: const TextStyle(
                      color: AppColors.accentBright,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _copy.headline,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 20),
              for (final (IconData, String, String) perk in _copy.perks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.control,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.borderSoft),
                        ),
                        child: Icon(perk.$1, size: 17, color: AppColors.accentBright),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              perk.$2,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              perk.$3,
                              style: const TextStyle(color: AppColors.textTertiary, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _PlanCard(
                      title: 'Monthly',
                      price: '\$3.99',
                      caption: 'per month',
                      selected: _plan == 0,
                      onTap: () => setState(() => _plan = 0),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PlanCard(
                      title: 'Yearly',
                      price: '\$24.99',
                      caption: '\$2.08 per month',
                      badge: 'Save 48%',
                      selected: _plan == 1,
                      onTap: () => setState(() => _plan = 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PanelPrimaryButton(
                label: _copy.cta,
                icon: Icons.lock_outline_rounded,
                onTap: () => AppFeedback.toast(
                  context,
                  'Billing is not connected in this build yet',
                  icon: Icons.info_outline_rounded,
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: PressableScale(
                  onTap: () => AppFeedback.toast(
                    context,
                    'Nothing to restore yet',
                    icon: Icons.info_outline_rounded,
                  ),
                  pressedScale: 0.95,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    child: Text(
                      'Restore purchases',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.price,
    required this.caption,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String price;
  final String caption;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.97,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentWash : AppColors.control,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.accentBright : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (badge != null) ...<Widget>[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              price,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(caption, style: const TextStyle(color: AppColors.textTertiary, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}
