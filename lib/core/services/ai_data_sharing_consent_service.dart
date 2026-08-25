import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// AI features that process user-selected content.
enum AiDataSharingFeature { profileAnalysis, chatAnalysis, photoEnhancement }

/// Central configuration for the AI processing disclosure shown before any
/// selected user content is uploaded for AI processing.
///
/// IMPORTANT:
/// - Vibelytics first sends selected content to its own backend.
/// - According to the current implementation/policy, selected source images are
///   processed temporarily and are not permanently stored on Vibelytics servers.
/// - If the Vibelytics backend forwards content to a third-party AI provider,
///   Apple requires that provider to be identified by its real company name.
abstract class AiDataSharingConfig {
  AiDataSharingConfig._();

  static const String privacyPolicyUrl = 'https://vibelytics.org/privacy.html';

  /// Vibelytics uses Replicate as its third-party AI processing provider.
  static const String profileAnalysisProvider = 'Replicate';

  static const String chatAnalysisProvider = 'Replicate';

  static const String photoEnhancementProvider = 'Replicate';

  static String providerFor(AiDataSharingFeature feature) {
    switch (feature) {
      case AiDataSharingFeature.profileAnalysis:
        return profileAnalysisProvider;
      case AiDataSharingFeature.chatAnalysis:
        return chatAnalysisProvider;
      case AiDataSharingFeature.photoEnhancement:
        return photoEnhancementProvider;
    }
  }

  static String featureTitle(AiDataSharingFeature feature) {
    switch (feature) {
      case AiDataSharingFeature.profileAnalysis:
        return 'Profile Analysis';
      case AiDataSharingFeature.chatAnalysis:
        return 'Chat Analysis';
      case AiDataSharingFeature.photoEnhancement:
        return 'Photo Enhancement';
    }
  }

  static String dataTitle(AiDataSharingFeature feature) {
    switch (feature) {
      case AiDataSharingFeature.profileAnalysis:
        return 'Selected profile screenshots/photos';
      case AiDataSharingFeature.chatAnalysis:
        return 'Selected chat screenshots';
      case AiDataSharingFeature.photoEnhancement:
        return 'Selected reference photo';
    }
  }

  static String dataDescription(AiDataSharingFeature feature) {
    switch (feature) {
      case AiDataSharingFeature.profileAnalysis:
        return 'The screenshots or photos you selected, including information visible inside them.';
      case AiDataSharingFeature.chatAnalysis:
        return 'The chat screenshots you selected, including messages, names, profile pictures, and other information visible inside them.';
      case AiDataSharingFeature.photoEnhancement:
        return 'The reference photo you selected and information needed to create the requested enhancement.';
    }
  }

  static String purpose(AiDataSharingFeature feature) {
    switch (feature) {
      case AiDataSharingFeature.profileAnalysis:
        return 'To generate the profile analysis you requested.';
      case AiDataSharingFeature.chatAnalysis:
        return 'To generate the conversation analysis you requested.';
      case AiDataSharingFeature.photoEnhancement:
        return 'To generate the AI-enhanced photo you requested.';
    }
  }

  static String backendDescription(AiDataSharingFeature feature) {
    switch (feature) {
      case AiDataSharingFeature.profileAnalysis:
        return 'Your selected screenshots/photos are securely sent to Vibelytics servers so we can perform the requested profile analysis.';
      case AiDataSharingFeature.chatAnalysis:
        return 'Your selected chat screenshots are securely sent to Vibelytics servers so we can perform the requested chat analysis.';
      case AiDataSharingFeature.photoEnhancement:
        return 'Your selected reference photo is securely sent to Vibelytics servers so we can perform the requested photo enhancement.';
    }
  }

  static String temporaryProcessingDescription(AiDataSharingFeature feature) {
    switch (feature) {
      case AiDataSharingFeature.profileAnalysis:
        return 'The selected source screenshots/photos are processed temporarily and are not permanently stored on Vibelytics servers.';
      case AiDataSharingFeature.chatAnalysis:
        return 'The selected source chat screenshots are processed temporarily and are not permanently stored on Vibelytics servers.';
      case AiDataSharingFeature.photoEnhancement:
        return 'The selected source reference photo is processed temporarily and is not permanently stored on Vibelytics servers.';
    }
  }

  static String thirdPartyDescription(AiDataSharingFeature feature) {
    final provider = providerFor(feature);
    return 'Your selected content is first sent securely to Vibelytics servers. The content needed for this AI feature is then sent from the Vibelytics backend to $provider, our third-party AI processing provider.';
  }
}

/// Stores explicit consent separately for each AI feature.
///
/// Increase [_consentVersion] whenever you materially change:
/// - the AI provider,
/// - the categories of data sent,
/// - the purpose of processing, or
/// - the disclosure shown to the user.
///
/// Increasing the version asks users for consent again.
class AiDataSharingConsentService {
  AiDataSharingConsentService._();

  static final AiDataSharingConsentService instance =
      AiDataSharingConsentService._();

  /// Changed to v2 because the disclosure text now explains the Vibelytics
  /// backend, temporary processing/no permanent source-image storage, and the
  /// third-party AI provider more clearly.
  static const int _consentVersion = 2;

  String _key(AiDataSharingFeature feature) =>
      'ai_data_sharing_${feature.name}_v$_consentVersion';

  Future<bool> hasConsent(AiDataSharingFeature feature) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key(feature)) ?? false;
  }

  Future<void> grantConsent(AiDataSharingFeature feature) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(feature), true);
  }

  Future<void> revokeConsent(AiDataSharingFeature feature) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(feature));
  }

  Future<void> revokeAllConsent() async {
    final prefs = await SharedPreferences.getInstance();
    for (final feature in AiDataSharingFeature.values) {
      await prefs.remove(_key(feature));
    }
  }

  /// Must be called BEFORE converting/uploading selected user content or
  /// starting the related AI API request.
  Future<bool> ensureConsent(
    BuildContext context,
    AiDataSharingFeature feature,
  ) async {
    if (await hasConsent(feature)) return true;
    if (!context.mounted) return false;

    final allowed =
        await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          isDismissible: false,
          enableDrag: false,
          backgroundColor: Colors.transparent,
          barrierColor: Colors.black.withValues(alpha: 0.58),
          builder: (_) => _AiDataSharingConsentSheet(feature: feature),
        ) ??
        false;

    if (!allowed) return false;

    await grantConsent(feature);
    return true;
  }
}

class _AiDataSharingConsentSheet extends StatelessWidget {
  const _AiDataSharingConsentSheet({required this.feature});

  final AiDataSharingFeature feature;

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    final uri = Uri.parse(AiDataSharingConfig.privacyPolicyUrl);

    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open the Privacy Policy.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;

    final featureTitle = AiDataSharingConfig.featureTitle(feature);
    final provider = AiDataSharingConfig.providerFor(feature);

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardBottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: screenHeight * 0.92),
        decoration: BoxDecoration(
          color: VColors.background(context),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _SheetHandle(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Header(featureTitle: featureTitle),
                    VSpace.v6,

                    _InfoCard(
                      icon: Icons.image_outlined,
                      title: 'What is processed',
                      value: AiDataSharingConfig.dataDescription(feature),
                    ),
                    VSpace.v3,

                    _InfoCard(
                      icon: Icons.cloud_outlined,
                      title: 'Sent securely to Vibelytics',
                      value: AiDataSharingConfig.backendDescription(feature),
                    ),
                    VSpace.v3,

                    _InfoCard(
                      icon: Icons.delete_outline_rounded,
                      title: 'Source image is not permanently stored',
                      value: AiDataSharingConfig.temporaryProcessingDescription(
                        feature,
                      ),
                      accent: VColors.success,
                    ),
                    VSpace.v3,

                    _InfoCard(
                      icon: Icons.auto_awesome_outlined,
                      title: 'AI processing provider',
                      value: AiDataSharingConfig.thirdPartyDescription(feature),
                    ),
                    VSpace.v3,

                    _InfoCard(
                      icon: Icons.track_changes_outlined,
                      title: 'Why it is used',
                      value: AiDataSharingConfig.purpose(feature),
                    ),
                    VSpace.v4,

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: VColors.accentPrimary.withValues(alpha: 0.08),
                        borderRadius: VRadii.lgRadius,
                        border: Border.all(
                          color: VColors.accentPrimary.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: VColors.accentPrimary.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: VRadii.mdRadius,
                            ),
                            child: const Icon(
                              Icons.shield_outlined,
                              color: VColors.accentPrimary,
                              size: 19,
                            ),
                          ),
                          VSpace.h3,
                          Expanded(
                            child: Text(
                              'Nothing will be sent for this AI processing request unless you choose Allow & Continue.',
                              style: VType.screenMeta.copyWith(
                                color: VColors.text(context),
                                fontWeight: FontWeight.w600,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    VSpace.v3,

                    Center(
                      child: TextButton.icon(
                        onPressed: () => _openPrivacyPolicy(context),
                        style: TextButton.styleFrom(
                          foregroundColor: VColors.accentPrimary,
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 17),
                        label: const Text('View Privacy Policy'),
                      ),
                    ),

                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'You can withdraw this permission later from Settings → Permissions.',
                          textAlign: TextAlign.center,
                          style: VType.screenMeta.copyWith(
                            color: VColors.textTer(context),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    VSpace.v2,

                    // Provider shown again in plain text so there is no
                    // ambiguity for the reviewer about who receives the data.
                    Center(
                      child: Text(
                        'Third-party AI provider: $provider',
                        textAlign: TextAlign.center,
                        style: VType.screenMeta.copyWith(
                          color: VColors.textTer(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            _BottomActions(
              onDecline: () => Navigator.of(context).pop(false),
              onAllow: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      child: Center(
        child: Container(
          width: 42,
          height: 5,
          decoration: BoxDecoration(
            color: VColors.border(context),
            borderRadius: VRadii.fullRadius,
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.featureTitle});

  final String featureTitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            gradient: VColors.aiGradient,
            borderRadius: VRadii.xlRadius,
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: Colors.white,
            size: 26,
          ),
        ),
        VSpace.h4,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AI Processing Permission',
                style: VType.screenSectionTitle.copyWith(
                  color: VColors.text(context),
                  fontWeight: FontWeight.w800,
                ),
              ),
              VSpace.v1,
              Text(
                'Before using $featureTitle, Vibelytics needs your permission to process the content you selected with AI.',
                style: VType.screenBody.copyWith(
                  color: VColors.textSec(context),
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.value,
    this.accent,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final iconColor = accent ?? VColors.accentPrimary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VColors.bgSec(context),
        borderRadius: VRadii.xlRadius,
        border: Border.all(color: VColors.border(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.10),
              borderRadius: VRadii.lgRadius,
            ),
            child: Icon(icon, size: 21, color: iconColor),
          ),
          VSpace.h3,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: VType.screenMeta.copyWith(
                    color: VColors.text(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                VSpace.v1,
                Text(
                  value,
                  style: VType.screenMeta.copyWith(
                    color: VColors.textSec(context),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({required this.onDecline, required this.onAllow});

  final VoidCallback onDecline;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      decoration: BoxDecoration(
        color: VColors.background(context),
        border: Border(top: BorderSide(color: VColors.border(context))),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onDecline,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                foregroundColor: VColors.text(context),
                side: BorderSide(color: VColors.border(context)),
                shape: RoundedRectangleBorder(borderRadius: VRadii.lgRadius),
              ),
              child: const Text(
                'Not Now',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          VSpace.h3,
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              onPressed: onAllow,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: VColors.accentPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: VRadii.lgRadius),
              ),
              icon: const Icon(Icons.check_rounded, size: 19),
              label: const Text(
                'Allow & Continue',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
