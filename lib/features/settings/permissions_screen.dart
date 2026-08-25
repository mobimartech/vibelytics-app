import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../components/navigation/standard_screen_app_bar.dart';
import '../../core/services/ai_data_sharing_consent_service.dart';
import '../../core/services/permission_coordinator.dart';
import '../../core/tokens/colors.dart';
import '../../core/tokens/radii.dart';
import '../../core/tokens/spacing.dart';
import '../../core/tokens/typography.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  List<AppPermissionInfo> _permissions = const [];
  final Map<AiDataSharingFeature, bool> _aiConsent = {};
  AppPermissionType? _activePermission;
  AiDataSharingFeature? _activeAiFeature;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadPermissions();
    }
  }

  Future<void> _loadPermissions() async {
    final permissions =
        await PermissionCoordinator.instance.getVisiblePermissions();

    final consent = <AiDataSharingFeature, bool>{};
    for (final feature in AiDataSharingFeature.values) {
      consent[feature] =
          await AiDataSharingConsentService.instance.hasConsent(feature);
    }

    if (!mounted) return;
    setState(() {
      _permissions = permissions;
      _aiConsent
        ..clear()
        ..addAll(consent);
      _isLoading = false;
      _activePermission = null;
      _activeAiFeature = null;
    });
  }

  Future<void> _handlePermissionAction(AppPermissionType type) async {
    setState(() => _activePermission = type);
    await PermissionCoordinator.instance.triggerAction(context, type);
    if (!mounted) return;
    await _loadPermissions();
  }

  Future<void> _handleAiConsent(AiDataSharingFeature feature) async {
    setState(() => _activeAiFeature = feature);

    final currentlyAllowed = _aiConsent[feature] ?? false;
    if (currentlyAllowed) {
      final revoke = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Withdraw AI data sharing permission?'),
              content: Text(
                'Vibelytics will stop sending new content for ${AiDataSharingConfig.featureTitle(feature)} to ${AiDataSharingConfig.providerFor(feature)}. You can allow it again the next time you use this feature.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Withdraw Permission'),
                ),
              ],
            ),
          ) ??
          false;

      if (revoke) {
        await AiDataSharingConsentService.instance.revokeConsent(feature);
      }
    } else {
      await AiDataSharingConsentService.instance.ensureConsent(context, feature);
    }

    if (!mounted) return;
    await _loadPermissions();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: StandardScreenAppBar(
        title: 'permissions.title'.tr(),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPermissions,
              child: ListView(
                padding: VSpace.screenH,
                children: [
                  VSpace.v4,
                  Text(
                    'permissions.subtitle'.tr(),
                    style: VType.screenBody.copyWith(
                      color: VColors.textSec(context),
                    ),
                  ),
                  VSpace.v6,
                  ..._permissions.map(
                    (info) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _PermissionCard(
                        info: info,
                        isBusy: _activePermission == info.type,
                        onPressed: info.isActionEnabled
                            ? () => _handlePermissionAction(info.type)
                            : null,
                      ),
                    ),
                  ),
                  VSpace.v5,
                  Text(
                    'AI Data Sharing',
                    style: VType.screenSectionTitle.copyWith(
                      color: VColors.text(context),
                    ),
                  ),
                  VSpace.v2,
                  Text(
                    'Control permission for Vibelytics to send content you select to the disclosed third-party AI provider for each AI feature.',
                    style: VType.screenSupporting.copyWith(
                      color: VColors.textSec(context),
                    ),
                  ),
                  VSpace.v4,
                  ...AiDataSharingFeature.values.map(
                    (feature) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _AiConsentCard(
                        feature: feature,
                        isAllowed: _aiConsent[feature] ?? false,
                        isBusy: _activeAiFeature == feature,
                        onPressed: () => _handleAiConsent(feature),
                      ),
                    ),
                  ),
                  VSpace.v6,
                ],
              ),
            ),
    );
  }
}

class _AiConsentCard extends StatelessWidget {
  const _AiConsentCard({
    required this.feature,
    required this.isAllowed,
    required this.isBusy,
    required this.onPressed,
  });

  final AiDataSharingFeature feature;
  final bool isAllowed;
  final bool isBusy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final statusColor = isAllowed ? VColors.success : VColors.textTer(context);
    final provider = AiDataSharingConfig.providerFor(feature);

    return Container(
      padding: VSpace.card,
      decoration: BoxDecoration(
        color: VColors.card(context),
        borderRadius: VRadii.lgRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: VRadii.mdRadius,
                ),
                child: Icon(
                  Icons.auto_awesome_outlined,
                  color: statusColor,
                  size: 20,
                ),
              ),
              VSpace.h3,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AiDataSharingConfig.featureTitle(feature),
                      style: VType.screenSectionTitle.copyWith(
                        color: VColors.text(context),
                      ),
                    ),
                    VSpace.v1,
                    Text(
                      'Third-party AI provider: $provider',
                      style: VType.screenSupporting.copyWith(
                        color: VColors.textSec(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          VSpace.v3,
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: VRadii.fullRadius,
                ),
                child: Text(
                  isAllowed ? 'Allowed' : 'Not Allowed',
                  style: VType.caption.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: onPressed,
                child: isBusy
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: VColors.accentPrimary,
                        ),
                      )
                    : Text(isAllowed ? 'Withdraw' : 'Review & Allow'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.info,
    required this.isBusy,
    required this.onPressed,
  });

  final AppPermissionInfo info;
  final bool isBusy;
  final VoidCallback? onPressed;

  Color _statusColor(BuildContext context) {
    switch (info.status) {
      case AppPermissionUiStatus.granted:
        return VColors.success;
      case AppPermissionUiStatus.limited:
        return VColors.warning;
      case AppPermissionUiStatus.denied:
        return VColors.textTer(context);
      case AppPermissionUiStatus.permanentlyDenied:
      case AppPermissionUiStatus.restricted:
        return VColors.error;
      case AppPermissionUiStatus.notApplicable:
        return VColors.textTer(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(context);

    return Container(
      padding: VSpace.card,
      decoration: BoxDecoration(
        color: VColors.card(context),
        borderRadius: VRadii.lgRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: VRadii.mdRadius,
                ),
                child: Icon(info.icon, color: statusColor, size: 20),
              ),
              VSpace.h3,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.titleKey.tr(),
                      style: VType.screenSectionTitle.copyWith(
                        color: VColors.text(context),
                      ),
                    ),
                    VSpace.v1,
                    Text(
                      info.descriptionKey.tr(),
                      style: VType.screenSupporting.copyWith(
                        color: VColors.textSec(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          VSpace.v3,
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: VRadii.fullRadius,
                ),
                child: Text(
                  info.statusKey.tr(),
                  style: VType.caption.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: onPressed,
                style: TextButton.styleFrom(
                  foregroundColor: onPressed == null
                      ? VColors.textTer(context)
                      : VColors.accentPrimary,
                ),
                child: isBusy
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: VColors.accentPrimary,
                        ),
                      )
                    : Text(info.actionLabelKey.tr()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
