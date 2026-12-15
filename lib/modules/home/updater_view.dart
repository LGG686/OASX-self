import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:oasx/api/update_info_model.dart';
import 'package:oasx/api/api_client.dart';

import 'package:oasx/translation/i18n_content.dart';

class UpdaterView extends StatefulWidget {
  const UpdaterView({super.key, this.load});
  final Future<UpdateInfoModel> Function()? load;
  @override
  State<UpdaterView> createState() => _UpdaterViewState();
}

class _UpdaterViewState extends State<UpdaterView> {
  late Future<UpdateInfoModel> request = load();
  Future<UpdateInfoModel> load() =>
      widget.load?.call() ?? ApiClient().getUpdateInfo();
  bool updating = false;
  @override
  Widget build(BuildContext context) => FutureBuilder<UpdateInfoModel>(
    future: request,
    builder: (ctx, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = snapshot.data;
      if (data == null || data.isUpdate == null) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined),
            const SizedBox(height: 12),
            const Text('无法获取 OAS 版本信息，请检查后端连接。'),
            TextButton.icon(
              onPressed: () => setState(() => request = load()),
              icon: const Icon(Icons.refresh),
              label: Text(I18n.retry.tr),
            ),
          ],
        );
      }
      final colors = Theme.of(context).colorScheme;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                data.isUpdate!
                    ? Icons.cloud_download_outlined
                    : Icons.check_circle_outline,
                color: colors.primary,
              ),
              Text(
                data.isUpdate!
                    ? I18n.findOasNewVersion.tr
                    : I18n.oasLatestVersion.tr,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text('${I18n.currentBranch.tr}  ${data.branch ?? "—"}'),
              FilledButton.icon(
                onPressed: updating
                    ? null
                    : () async {
                        setState(() => updating = true);
                        try {
                          await ApiClient().getExecuteUpdate();
                        } finally {
                          if (mounted) setState(() => updating = false);
                        }
                      },
                icon: const Icon(Icons.system_update_alt, size: 17),
                label: Text(I18n.executeUpdate.tr),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (data.currentCommit != null)
            _commit(data.currentCommit!, I18n.localRepo.tr),
          if (data.latestCommit != null)
            _commit(data.latestCommit!, I18n.remoteRepo.tr),
          const SizedBox(height: 18),
          Text(
            I18n.detailedSubmissionHistory.tr,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final row in data.commit ?? const <List<String>>[])
            _commit(row, ''),
        ],
      );
    },
  );
  Widget _commit(List<String> row, String repo) {
    final colors = Theme.of(context).colorScheme;
    final hash = row.firstOrNull ?? '';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (repo.isNotEmpty) Text(repo),
              Tooltip(
                message: hash,
                child: SelectableText(
                  hash.length > 7 ? hash.substring(0, 7) : hash,
                  style: TextStyle(
                    fontFamily: 'Consolas',
                    color: colors.primary,
                  ),
                ),
              ),
              if (row.length > 1) Text(row[1]),
              if (row.length > 2)
                Text(row[2], style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          if (row.length > 3) SelectableText(row[3]),
        ],
      ),
    );
  }
}
