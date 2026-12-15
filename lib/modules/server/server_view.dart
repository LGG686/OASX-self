import 'package:oasx/modules/common/widgets/desktop_controls.dart';
import 'dart:math' as math;
import 'package:oasx/utils/platform_utils.dart';
import 'package:expansion_tile_group/expansion_tile_group.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:styled_widget/styled_widget.dart';

import 'package:oasx/modules/common/widgets/appbar.dart';
import 'package:oasx/modules/log/log_widget.dart';
import 'package:oasx/modules/server/controllers/server_controller.dart';
import 'package:oasx/modules/server/widgets/deploy_section_panel.dart';
import 'package:oasx/translation/i18n_content.dart';

class ServerView extends StatelessWidget {
  const ServerView({super.key});

  @override
  Widget build(BuildContext context) {
    if (PlatformUtils.isWindows) {
      return Scaffold(
        appBar: buildPlatformAppBar(
          context,
          routePath: '/server',
          compactCaption: true,
        ),
        body: const DeployWorkspace(),
      );
    }
    return Scaffold(
      appBar: buildPlatformAppBar(context, routePath: '/server'),
      floatingActionButton: _buildStartServerButton(),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final serverController = Get.find<ServerController>();
          return SingleChildScrollView(
            child: Column(
              spacing: 6,
              children: [
                ExpansionTileGroup(
                  toggleType: ToggleType.expandOnlyCurrent,
                  children: [_buildPathSection(context)],
                ),
                DeploySectionPanel(maxHeight: constraints.maxHeight - 200),
                LogWidget(
                  key: ValueKey(serverController.hashCode),
                  controller: serverController,
                  title: I18n.setupLog.tr,
                ).constrained(height: constraints.maxHeight - 200),
              ],
            ).padding(right: 10, left: 10),
          );
        },
      ),
    );
  }

  ExpansionTileItem _buildPathSection(BuildContext context) {
    final path = GetX<ServerController>(
      builder: (controller) {
        return <Widget>[
          Text(
            I18n.rootPathServer.tr,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(width: 10),
          Text(controller.rootPathServer.value),
          TextButton(
            onPressed: () async {
              final selectedDirectory = await FilePicker.platform
                  .getDirectoryPath();
              if (selectedDirectory == null) {
                return;
              }
              controller.updateRootPathServer(selectedDirectory);
            },
            child: Text(I18n.selectRootPathServer.tr),
          ),
        ].toRow();
      },
    );
    final pass = GetX<ServerController>(
      builder: (controller) {
        return <Widget>[
          controller.rootPathAuthenticated.value
              ? const Icon(Icons.check_circle, color: Colors.green)
              : const Icon(Icons.error, color: Colors.red),
          Text(
            controller.rootPathAuthenticated.value
                ? I18n.rootPathCorrect.tr
                : I18n.rootPathIncorrect.tr,
          ),
        ].toRow();
      },
    );

    return ExpansionTileItem(
      initiallyExpanded: false,
      isHasTopBorder: false,
      isHasBottomBorder: false,
      collapsedBackgroundColor: Theme.of(
        context,
      ).colorScheme.secondaryContainer.withValues(alpha: 0.24),
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      title: pass,
      children: [path, Text(I18n.rootPathServerHelp.tr)],
    );
  }

  Widget _buildStartServerButton() {
    return GetX<ServerController>(
      builder: (controller) {
        if (!controller.rootPathAuthenticated.value) {
          return const SizedBox(width: 100, height: 100);
        }
        return FloatingActionButton(
          onPressed: () {
            if (controller.isDeployLoading.value) {
              return;
            }
            controller.run();
          },
          child: Obx(
            () => AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: controller.isDeployLoading.value
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 3,
                      ),
                    )
                  : const Icon(Icons.auto_mode_rounded),
            ),
          ),
        );
      },
    );
  }
}

class DeployWorkspace extends StatefulWidget {
  const DeployWorkspace({super.key});
  @override
  State<DeployWorkspace> createState() => DeployWorkspaceState();
}

class DeployWorkspaceState extends State<DeployWorkspace> {
  final server = Get.find<ServerController>();
  double? logsHeight;
  Future<void> choose() async {
    final root = await FilePicker.platform.getDirectoryPath();
    if (mounted && root != null) server.updateRootPathServer(root);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (ctx, c) => Obx(() {
        final ready = server.rootPathAuthenticated.value,
            busy = server.isDeployLoading.value;
        final collapsed = server.collapseLog.value;
        final limit = math.max(86.0, c.maxHeight - 164);
        final logs = collapsed
            ? 58.0
            : (logsHeight ?? (ready ? c.maxHeight * .28 : c.maxHeight * .5))
                  .clamp(86.0, limit)
                  .toDouble();
        final path = server.rootPathServer.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: colors.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Tooltip(
                    message: ready
                        ? I18n.rootPathCorrect.tr
                        : I18n.rootPathIncorrect.tr,
                    child: Icon(
                      ready ? Icons.check_circle_outline : Icons.error_outline,
                      color: ready ? Colors.green : colors.error,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (c.maxWidth > 680) ...[
                    Text(I18n.rootPathServer.tr),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Tooltip(
                      message: path,
                      child: Text(
                        path == 'Please set OAS root path'
                            ? '未选择 OAS 根目录'
                            : path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: I18n.rootPathServerHelp.tr,
                    icon: const Icon(Icons.help_outline, size: 17),
                    onPressed: () => Get.dialog(
                      DesktopDialog(
                        title: I18n.rootPathServer.tr,
                        icon: Icons.folder_open,
                        child: Text(I18n.rootPathServerHelp.tr),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : choose,
                    icon: const Icon(Icons.folder_open, size: 16),
                    label: Text(I18n.selectRootPathServer.tr),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: ready && !busy
                        ? () {
                            server.collapseLog.value = false;
                            server.run();
                          }
                        : null,
                    icon: busy
                        ? const SizedBox.square(
                            dimension: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.play_arrow, size: 18),
                    label: Text(busy ? '部署中' : '启动部署'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ready
                  ? LayoutBuilder(
                      builder: (ctx, box) => DeploySectionPanel(
                        key: ValueKey(path),
                        maxHeight: box.maxHeight,
                        docked: true,
                      ),
                    )
                  : Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.folder_off_outlined,
                              size: 26,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              I18n.rootPathIncorrect.tr,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '请选择包含 config/deploy.yaml 的 OAS 目录',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            DockGrip(
              vertical: false,
              key: const ValueKey('deploy-logs-grip'),
              onMove: (p) {
                final local = (ctx.findRenderObject()! as RenderBox)
                    .globalToLocal(p);
                server.collapseLog.value = false;
                setState(
                  () => logsHeight = (c.maxHeight - local.dy - 4).clamp(
                    86.0,
                    limit,
                  ),
                );
              },
              onReset: () => setState(() => logsHeight = null),
            ),
            SizedBox(
              height: logs,
              child: LogWidget(controller: server, title: I18n.setupLog.tr),
            ),
          ],
        );
      }),
    );
  }
}
