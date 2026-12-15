import 'package:oasx/modules/common/widgets/desktop_controls.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:oasx/modules/home/updater_view.dart';
import 'package:oasx/modules/settings/controllers/settings_controller.dart';
import 'package:oasx/service/script_service.dart';
import 'package:oasx/translation/i18n_content.dart';

class AutoScriptButton extends StatelessWidget {
  const AutoScriptButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () {
        Get.dialog(
          DesktopDialog(
            title: I18n.autoRunScriptList.tr,
            icon: Icons.play_circle_outline,
            width: 450,
            child: const AutoScriptDialogContent(),
          ),
        );
      },
      icon: const Icon(Icons.settings_outlined, size: 19),
    );
  }
}

void updater() {
  Get.dialog(
    DesktopDialog(
      title: I18n.updater.tr,
      icon: Icons.system_update_alt,
      width: 820,
      child: const UpdaterView(),
    ),
  );
}

void killServer() {
  final settingsController = Get.find<SettingsController>();
  final isKilling = false.obs;

  Get.dialog(
    Obx(() {
      final killing = isKilling.value;
      return DesktopDialog(
        title: '结束 OAS 服务',
        icon: Icons.power_settings_new,
        canClose: !killing,
        width: 430,
        actions: [
          TextButton(
            onPressed: killing
                ? null
                : () {
                    if (Get.isDialogOpen ?? false) {
                      Get.back();
                    }
                  },
            child: Text(I18n.cancel.tr),
          ),
          FilledButton(
            onPressed: killing
                ? null
                : () async {
                    isKilling.value = true;
                    var closedByTimeout = false;
                    final autoCloseTimer = Timer(
                      const Duration(seconds: 5),
                      () {
                        closedByTimeout = true;
                        if (Get.isDialogOpen ?? false) {
                          Get.back();
                        }
                      },
                    );
                    try {
                      final success = await settingsController.killServer();
                      if (success) {
                        if (!closedByTimeout && (Get.isDialogOpen ?? false)) {
                          Get.back();
                        }
                        return;
                      }
                      if (!closedByTimeout) {
                        isKilling.value = false;
                      }
                    } finally {
                      autoCloseTimer.cancel();
                    }
                  },
            child: killing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(I18n.confirm.tr),
          ),
        ],
        child: Text(I18n.areYouSureKill.tr),
      );
    }),
    barrierDismissible: false,
  );
}

class AutoScriptDialogContent extends StatelessWidget {
  const AutoScriptDialogContent({super.key});

  @override
  Widget build(BuildContext context) {
    final scriptService = Get.find<ScriptService>();
    return Obx(() {
      final scripts = scriptService.scriptModelMap.keys.toList()..sort();
      if (scripts.isEmpty) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Center(child: Text(I18n.noData.tr)),
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final name in scripts)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(name, overflow: TextOverflow.ellipsis),
              value: scriptService.autoScriptList.contains(name),
              onChanged: (v) => scriptService.updateAutoScript(name, v),
            ),
        ],
      );
    });
  }
}
