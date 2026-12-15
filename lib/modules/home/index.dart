import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/common/widgets/add_config_dialog.dart';
import 'package:oasx/modules/common/widgets/appbar.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/widgets/config_workbench.dart';
import 'package:oasx/modules/server/controllers/server_controller.dart';
import 'package:oasx/service/script_service.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/utils/check_version.dart';
import 'package:oasx/utils/platform_utils.dart';

part 'home_view_actions.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key, this.standalone = true});

  final bool standalone;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final scriptService = Get.find<ScriptService>();
  final controller = Get.find<HomeDashboardController>();
  bool _startupRequested = false;
  bool get _workbenchReady =>
      !controller.isStartupChecking.value &&
      controller.startupLoadingMessage.value.isEmpty &&
      !controller.isStartupConnectionFailed.value &&
      _startupRequested;

  void _openSettings() {
    final dispatch = controller.dockCommand;
    if (_workbenchReady && dispatch != null) {
      dispatch('settings');
    } else {
      Get.toNamed('/settings');
    }
  }

  Widget _statusText() {
    final script = controller.activeScriptModel;
    return Text(
      script == null
          ? ''
          : '${script.name}   ·   已启用 ${controller.enabledTaskNamesFor(script).length} 项',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  bool _isAddingScript = false;
  bool _isRefreshingScripts = false;

  void _setAddingScript(bool value) {
    if (!mounted) {
      return;
    }
    setState(() {
      _isAddingScript = value;
    });
  }

  void _setRefreshingScripts(bool value) {
    if (!mounted) {
      return;
    }
    setState(() {
      _isRefreshingScripts = value;
    });
  }

  @override
  void initState() {
    super.initState();
    if (!PlatformUtils.isWeb) {
      Future.delayed(const Duration(milliseconds: 300), () {
        checkUpdate();
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _startupRequested = true);
      unawaited(controller.checkStartupConnection());
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      child: Stack(
        children: [
          _buildDashboardBody(),
          Obx(() {
            final message = controller.startupLoadingMessage.value;
            if (message.isEmpty) {
              return const SizedBox.shrink();
            }
            return Positioned.fill(
              child: _StartupLoadingOverlay(
                message: message,
                autoDeploying: controller.isStartupAutoDeploying.value,
              ),
            );
          }),
        ],
      ),
    );

    if (!widget.standalone) {
      return body;
    }

    return Scaffold(
      backgroundColor: PlatformUtils.isWindows
          ? (Theme.of(context).brightness == Brightness.dark
                ? const Color(0xff111213)
                : Colors.white)
          : null,
      appBar: buildPlatformAppBar(
        context,
        routePath: '/home',
        compactCaption: PlatformUtils.isWindows,
        trailingActions: PlatformUtils.isWindows
            ? [
                Obx(
                  () => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_workbenchReady) ...[
                        if (MediaQuery.sizeOf(context).width > 810)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 220),
                            child: _statusText(),
                          ),
                        for (final action in const [
                          ('back', '后退', Icons.arrow_back),
                          ('forward', '前进', Icons.arrow_forward),
                          ('side', '实例与任务', Icons.view_sidebar_outlined),
                          ('logs', '日志', Icons.vertical_align_bottom),
                        ])
                          IconButton(
                            tooltip: action.$2,
                            icon: Icon(action.$3, size: 18),
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                controller.dockCommand?.call(action.$1),
                          ),
                      ],
                      IconButton(
                        key: ValueKey(
                          _workbenchReady
                              ? 'home-settings'
                              : 'startup-settings',
                        ),
                        tooltip: I18n.setting.tr,
                        icon: const Icon(Icons.settings_outlined, size: 19),
                        visualDensity: VisualDensity.compact,
                        onPressed: _openSettings,
                      ),
                    ],
                  ),
                ),
              ]
            : PlatformUtils.usesDesktopLayout
            ? [
                IconButton(
                  tooltip: I18n.setting.tr,
                  onPressed: () => Get.toNamed('/settings'),
                  icon: const Icon(Icons.settings_rounded),
                ),
              ]
            : const [],
      ),
      body: body,
    );
  }
}

class _StartupLoadingOverlay extends StatelessWidget {
  const _StartupLoadingOverlay({
    required this.message,
    required this.autoDeploying,
  });

  final String message;
  final bool autoDeploying;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.25),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(),
                ),
                const SizedBox(height: 14),
                Text(
                  message.tr,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (autoDeploying) const _AutoDeployStatusView(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AutoDeployStatusView extends StatelessWidget {
  const _AutoDeployStatusView();

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<ServerController>()) {
      return const SizedBox.shrink();
    }
    final controller = Get.find<ServerController>();
    return Obx(() {
      final log = controller.latestLog.value.trim();
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (log.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              log,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Get.toNamed('/server'),
            icon: const Icon(Icons.open_in_new_rounded),
            label: Text(I18n.homeGoDeployPage.tr),
          ),
        ],
      );
    });
  }
}
