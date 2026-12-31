import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/widgets/config_collection_script_label.dart';
import 'package:oasx/modules/home/widgets/config_collection_task_preview.dart';
import 'package:oasx/translation/i18n_content.dart';

class ConfigCollectionTile extends StatelessWidget {
  const ConfigCollectionTile({
    super.key,
    required this.controller,
    required this.script,
    required this.onTap,
    required this.onTogglePower,
    required this.onRename,
    required this.onExport,
    required this.onDelete,
    this.allowReorder = false,
    this.canMoveUp = true,
    this.canMoveDown = true,
    this.onMoveUp,
    this.onMoveDown,
  });

  static const _actionSpacing = 8.0;
  static const _compactLayoutThreshold = 200.0;
  final HomeDashboardController controller;
  final ScriptModel script;
  final VoidCallback onTap;
  final VoidCallback onTogglePower;
  final VoidCallback onRename;
  final VoidCallback onExport;
  final VoidCallback onDelete;
  final bool allowReorder;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        return Obx(() {
          final isActive = controller.activeScriptName.value == script.name;
          final showLinkCheckbox = controller.isLinkModeEnabled.value;
          final isLinked = controller.isScriptLinked(script.name);
          final isDragCopyLoading = controller.isDragCopyPendingFor(
            script.name,
          );
          final compactThreshold =
              ConfigCollectionTile._compactLayoutThreshold +
              (showLinkCheckbox ? 64 : 0);
          final isCompact = constraints.maxWidth < compactThreshold;
          final rowColor = isActive
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.24)
              : theme.cardColor;
          final accentColor = _accentColor(
            context,
            controller.scriptCollectionStateFor(script),
          );
          return Material(
            color: rowColor,
            child: InkWell(
              onTap: isDragCopyLoading ? null : onTap,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: isCompact ? 8 : 10,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (showLinkCheckbox) ...[
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: Checkbox(
                          value: isLinked,
                          onChanged: (value) => controller.setScriptLinked(
                            script.name,
                            value ?? false,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      const SizedBox(width: 2),
                    ],
                    Expanded(
                      child: Stack(
                        children: [
                          AbsorbPointer(
                            absorbing: isDragCopyLoading,
                            child: _ScriptMeta(
                              script: script,
                              compact: isCompact,
                              accentColor: accentColor,
                              allowReorder: allowReorder,
                              canMoveUp: canMoveUp,
                              canMoveDown: canMoveDown,
                              onMoveUp: onMoveUp,
                              onMoveDown: onMoveDown,
                              powerButton: _PowerButton(
                                onTogglePower: onTogglePower,
                              ),
                              popupButton: _ActionMenuButton(
                                onRename: onRename,
                                onExport: onExport,
                                onDelete: onDelete,
                              ),
                            ),
                          ),
                          if (isDragCopyLoading)
                            const Positioned.fill(
                              child: _DragCopyLoadingMask(),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }

  Color _accentColor(BuildContext context, HomeScriptStateFilter value) {
    final scheme = Theme.of(context).colorScheme;
    return switch (value) {
      HomeScriptStateFilter.running => Colors.green.shade600,
      HomeScriptStateFilter.stopped => scheme.outline,
      HomeScriptStateFilter.abnormal => Colors.orange.shade700,
      HomeScriptStateFilter.offline => Colors.orange.shade700,
      HomeScriptStateFilter.all => scheme.outline,
    };
  }
}

class _ScriptMeta extends StatelessWidget {
  const _ScriptMeta({
    required this.script,
    required this.compact,
    required this.accentColor,
    required this.powerButton,
    required this.popupButton,
    required this.allowReorder,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final ScriptModel script;
  final bool compact;
  final Color accentColor;
  final Widget powerButton;
  final Widget popupButton;
  final bool allowReorder;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  List<Widget> _reorderButtons() {
    if (!allowReorder) {
      return const [];
    }
    return [
      _ReorderButton(
        key: ValueKey<String>('config-move-up-${script.name}'),
        icon: Icons.arrow_upward_rounded,
        tooltip: '上移',
        onPressed: canMoveUp ? onMoveUp : null,
      ),
      _ReorderButton(
        key: ValueKey<String>('config-move-down-${script.name}'),
        icon: Icons.arrow_downward_rounded,
        tooltip: '下移',
        onPressed: canMoveDown ? onMoveDown : null,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _RegularAccentBar(
              key: ValueKey<String>('config-accent-bar-${script.name}'),
              color: accentColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    runSpacing: 2,
                    children: [
                      ..._reorderButtons(),
                      powerButton,
                      popupButton,
                    ],
                  ),
                  const SizedBox(height: 4),
                  ConfigCollectionScriptLabel(script: script, centered: true),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _RegularAccentBar(
            key: ValueKey<String>('config-accent-bar-${script.name}'),
            color: accentColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConfigCollectionScriptLabel(script: script, centered: false),
                const SizedBox(height: 6),
                ConfigCollectionTaskPreview(script: script),
              ],
            ),
          ),
          const SizedBox(width: ConfigCollectionTile._actionSpacing),
          ..._reorderButtons(),
          powerButton,
          popupButton,
        ],
      ),
    );
  }
}

class _DragCopyLoadingMask extends StatelessWidget {
  const _DragCopyLoadingMask();

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.68),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      ),
    );
  }
}

class _RegularAccentBar extends StatelessWidget {
  const _RegularAccentBar({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 6,
      height: double.infinity,
      child: Center(
        child: FractionallySizedBox(
          heightFactor: 0.8,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReorderButton extends StatelessWidget {
  const _ReorderButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 28, height: 32),
      padding: EdgeInsets.zero,
      iconSize: 18,
      icon: Icon(icon),
    );
  }
}

class _PowerButton extends StatelessWidget {
  const _PowerButton({required this.onTogglePower});

  final VoidCallback onTogglePower;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTogglePower,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      padding: EdgeInsets.zero,
      iconSize: 23,
      icon: const Icon(Icons.power_settings_new_rounded),
    );
  }
}

class _ActionMenuButton extends StatelessWidget {
  const _ActionMenuButton({
    required this.onRename,
    required this.onExport,
    required this.onDelete,
    this.allowReorder = false,
    this.canMoveUp = true,
    this.canMoveDown = true,
    this.onMoveUp,
    this.onMoveDown,
  });

  final VoidCallback onRename;
  final VoidCallback onExport;
  final VoidCallback onDelete;
  final bool allowReorder;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 32,
      child: PopupMenuButton<String>(
        padding: EdgeInsets.zero,
        tooltip: '',
        icon: const Icon(Icons.more_vert_rounded, size: 18),
        onSelected: (value) async {
          if (value == 'rename') {
            onRename();
            return;
          }
          if (value == 'export') {
            onExport();
            return;
          }
          onDelete();
        },
        itemBuilder: (context) => [
          PopupMenuItem(value: 'rename', child: Text(I18n.rename.tr)),
          PopupMenuItem(value: 'export', child: Text(I18n.configExport.tr)),
          PopupMenuItem(value: 'delete', child: Text(I18n.delete.tr)),
        ],
      ),
    );
  }
}
