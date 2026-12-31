part of 'log_center_panel.dart';

/// Error report preview, screenshots, log text and task-colored action map.
class LogCenterErrorDetailView extends StatefulWidget {
  const LogCenterErrorDetailView({
    super.key,
    required this.controller,
    required this.detailScrollController,
    required this.detailHorizontalScrollController,
  });
  final ScriptLogBrowserController controller;
  final ScrollController detailScrollController;
  final ScrollController detailHorizontalScrollController;

  @override
  State<LogCenterErrorDetailView> createState() =>
      _LogCenterErrorDetailViewState();
}

class _LogCenterErrorDetailViewState extends State<LogCenterErrorDetailView> {
  final ScrollController _logScrollController = ScrollController();
  final ScrollController _logHorizontalScrollController = ScrollController();
  String _cachedKey = '';
  ErrorLogSummary? _cachedSummary;
  ScriptAnalysisSnapshot? _cachedAnalysis;

  @override
  void dispose() {
    _logScrollController.dispose();
    _logHorizontalScrollController.dispose();
    super.dispose();
  }

  void _ensureDetailCache(ScriptErrorLogDetail detail) {
    final key =
        '${detail.id}:${detail.timestampMs}:${detail.log.size}:${detail.log.content.length}';
    if (_cachedKey == key) return;
    _cachedKey = key;
    _cachedSummary = ErrorLogSummary.parse(
      detail.log.content,
      truncated: detail.log.truncated,
    );
    _cachedAnalysis = analyzeErrorLog(detail);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.controller;
    return Obx(() {
      final detail = controller.selectedErrorDetail.value;
      if (detail == null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _header(theme, controller, null),
            ),
            Expanded(
              child: Center(
                child: controller.errorDetailLoading.value
                    ? const CircularProgressIndicator()
                    : Text(
                        controller.errorMessage.value.isEmpty
                            ? '请选择错误日志'
                            : controller.errorMessage.value,
                      ),
              ),
            ),
          ],
        );
      }
      _ensureDetailCache(detail);
      final summary = _cachedSummary!;
      final exporting = controller.exportingErrorReport.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _header(theme, controller, summary),
          ),
          Expanded(
            child: Scrollbar(
              controller: widget.detailScrollController,
              thumbVisibility: true,
              child: ListView(
                controller: widget.detailScrollController,
                padding: const EdgeInsets.only(right: 8, bottom: 16),
                children: [
                  _ErrorDetailSection(
                    borderColor: colors.error.withValues(alpha: .22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: colors.error,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text('错误摘要', style: theme.textTheme.titleSmall),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SelectableText(
                          summary.type,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.error,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          controller.formatErrorTimestamp(
                            detail.timestampMs,
                            detail.time,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '配置：${detail.scriptName ?? "归属未确认"}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ErrorDetailSection(
                    borderColor: colors.secondary.withValues(alpha: .25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.photo_library_outlined,
                              size: 20,
                              color: colors.secondary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '错误截图（${detail.images.length}）',
                              style: theme.textTheme.titleSmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (detail.images.isEmpty)
                          Text(
                            '没有错误截图',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          )
                        else
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final image in detail.images)
                                LogCenterErrorImageCard(
                                  controller: controller,
                                  detail: detail,
                                  image: image,
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ErrorDetailSection(
                    borderColor: colors.primary.withValues(alpha: .2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.description_outlined,
                              size: 20,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '导出错误报告',
                              style: theme.textTheme.titleSmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          title: const Text('任务详细设置'),
                          subtitle: const Text(
                            '报告中以表格展示最后报错任务的当前设置；无可用设置时留空。',
                          ),
                          value: controller.includeErrorTaskSettings.value,
                          onChanged: exporting
                              ? null
                              : (value) {
                                  controller.includeErrorTaskSettings.value =
                                      value ?? false;
                                },
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 46),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: exporting
                              ? null
                              : controller.exportErrorReport,
                          icon: exporting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.file_download_outlined,
                                  size: 20,
                                ),
                          label: Text(
                            exporting
                                ? '正在制作报告…'
                                : '下载 Markdown 报告（图片和日志）',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '仅点击下载后制作。截图内嵌，需使用支持 data URI 的 Markdown 阅读器；设置为导出时的保存值，并非历史快照。',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ErrorDetailSection(
                    borderColor: colors.outlineVariant.withValues(alpha: .8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.article_outlined,
                              size: 20,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 8),
                            Text('错误日志', style: theme.textTheme.titleSmall),
                            const Spacer(),
                            IconButton(
                              tooltip: I18n.copy.tr,
                              onPressed: controller.copySelectedErrorLog,
                              icon: const Icon(
                                Icons.content_copy_rounded,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                        if (detail.log.truncated)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              '日志超过接口上限（1 MiB），预览、报告与点击图仅包含返回部分。',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.error,
                              ),
                            ),
                          ),
                        _buildErrorLogView(context, controller, detail),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ActionPathCard(
                    key: ValueKey(detail.id),
                    data: _cachedAnalysis!,
                    colorByTask: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _header(
    ThemeData theme,
    ScriptLogBrowserController controller,
    ErrorLogSummary? summary,
  ) {
    return Row(
      children: [
        IconButton.filledTonal(
          tooltip: I18n.back.tr,
          onPressed: controller.backToErrorList,
          style: IconButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            summary?.task.tr ?? controller.selectedErrorTitle.value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorLogView(
    BuildContext context,
    ScriptLogBrowserController controller,
    ScriptErrorLogDetail detail,
  ) {
    final lines = controller.selectedErrorLogLines;
    if (controller.errorLogPreparing.value && lines.isEmpty) {
      return const SizedBox(
        height: 160,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (lines.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            controller.errorMessage.value.isEmpty
                ? (detail.log.content.isEmpty ? '暂无日志' : '日志尚未解析，可使用右上角复制按钮获取完整文本')
                : controller.errorMessage.value,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }
    final wrap = controller.wrapLines.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.errorLogAppending.value)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        SizedBox(
          height: 340,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Theme.of(
                  context,
                ).colorScheme.outlineVariant.withValues(alpha: .65),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: _buildErrorLogScrollable(context, controller, lines, wrap),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorLogScrollable(
    BuildContext context,
    ScriptLogBrowserController controller,
    List<String> lines,
    bool wrap,
  ) {
    Widget verticalList = ListView.builder(
      controller: _logScrollController,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      itemCount: lines.length,
      itemBuilder: (context, index) {
        return LogCenterLogText(
          line: lines[index],
          maxLines: wrap ? null : 1,
          overflow: wrap ? TextOverflow.clip : TextOverflow.visible,
          softWrap: wrap,
        );
      },
    );
    if (wrap) {
      return Scrollbar(
        controller: _logScrollController,
        thumbVisibility: true,
        notificationPredicate: (notification) =>
            notification.metrics.axis == Axis.vertical,
        child: verticalList,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = Theme.of(context).textTheme.bodyMedium?.fontSize ?? 14;
        final estimatedWidth =
            controller.selectedErrorLogMaxWidthScore.value * fontSize * 0.64 +
            48;
        final width = estimatedWidth < constraints.maxWidth
            ? constraints.maxWidth
            : estimatedWidth;
        return Scrollbar(
          controller: _logHorizontalScrollController,
          thumbVisibility: width > constraints.maxWidth,
          notificationPredicate: (notification) =>
              notification.metrics.axis == Axis.horizontal,
          child: SingleChildScrollView(
            controller: _logHorizontalScrollController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: width, child: verticalList),
          ),
        );
      },
    );
  }
}

class _ErrorDetailSection extends StatelessWidget {
  const _ErrorDetailSection({required this.child, required this.borderColor});
  final Widget child;
  final Color borderColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: borderColor),
    ),
    child: child,
  );
}
