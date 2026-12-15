import 'package:oasx/modules/common/widgets/desktop_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:oasx/service/app_update/models/app_update_plan.dart';
import 'package:oasx/service/app_update_service.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:styled_widget/styled_widget.dart';

/// Renders the shared app update dialog.
class AppUpdateDialog extends StatelessWidget {
  /// Creates the shared app update dialog.
  const AppUpdateDialog({super.key, required this.plan, required this.service});

  /// Update plan resolved for the current platform.
  final AppUpdatePlan plan;

  /// Service used to trigger update actions.
  final AppUpdateService service;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => DesktopDialog(
        title: I18n.findNewVersion.tr,
        icon: Icons.system_update_alt,
        width: 620,
        canClose: !service.isInstalling.value,
        actions: [
          TextButton(
            onPressed: () => service.openReleasePage(plan.release),
            child: Text(I18n.openReleasePage.tr),
          ),
          if (plan.canInstallInApp)
            FilledButton(
              onPressed: service.isInstalling.value
                  ? null
                  : () => service.installUpdate(plan),
              child: Text(
                service.isInstalling.value
                    ? I18n.updateDownloading.tr
                    : plan.installActionKey.tr,
              ),
            ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 14,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${I18n.currentVersion.tr}  ${plan.currentVersion}'),
                const Icon(Icons.arrow_forward, size: 16),
                Text(
                  '${I18n.latestVersion.tr}  ${plan.release.version ?? "—"}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const Divider(height: 28),
            if (!plan.canInstallInApp) Text(I18n.updateReleasePageOnly.tr),
            MarkdownBody(data: plan.release.body ?? ''),
            if (service.isInstalling.value) ...[
              const SizedBox(height: 14),
              _buildProgressSection(),
            ],
          ],
        ),
      ),
    );
  }

  /// Builds the download progress section shown above the action buttons.
  Widget _buildProgressSection() {
    if (!service.isInstalling.value) {
      return const SizedBox.shrink();
    }
    final progress = service.downloadProgress.value;
    final hasKnownTotal = progress >= 0;
    return <Widget>[
      LinearProgressIndicator(value: hasKnownTotal ? progress : null),
      Text(service.downloadProgressLabel.value),
    ].toColumn(
      crossAxisAlignment: CrossAxisAlignment.start,
      separator: const SizedBox(height: 6),
    );
  }
}
