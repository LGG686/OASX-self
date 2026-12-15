part of 'desktop_workbench.dart';

extension _WindowsDock on _DesktopWorkbenchState {
  HomeDashboardController get _model => widget.controller;
  String get _current {
    if (_tool != null) return _tool!.id;
    if (_settings) return '@settings';
    final task = _model.activeTaskName.value;
    if (task.isNotEmpty) return task;
    return switch (_model.activeWorkbenchTab.value) {
      HomeWorkbenchTab.stats => '@stats',
      HomeWorkbenchTab.analysis => '@analysis',
      _ => '@home',
    };
  }

  void _command(String command) {
    switch (command) {
      case 'saveLayout':
        _saveLayout();
      case 'side':
        _redraw(() => _hideSide = !_hideSide);
      case 'logs':
        _redraw(() => _logs = !(_logs ?? (context.size!.height > 570)));
      case 'settings':
        _go('@settings');
      case 'back':
        _travel(_back, _forward);
      case 'forward':
        _travel(_forward, _back);
    }
  }

  Future<void> _travel(List<String> from, List<String> to) async {
    if (from.isEmpty) return;
    final old = _current, target = from.last;
    if (await _navigate(target) && mounted) {
      from.removeLast();
      to.add(old);
    }
  }

  Future<void> _go(String id) async {
    final old = _current;
    if (id == old) return;
    if (await _navigate(id) && mounted) {
      _back.add(old);
      _forward.clear();
    }
  }

  Future<bool> _navigate(String id) async {
    if (id.startsWith('@')) {
      final tab = switch (id) {
        '@stats' => HomeWorkbenchTab.stats,
        '@analysis' => HomeWorkbenchTab.analysis,
        _ => HomeWorkbenchTab.status,
      };
      await widget.onChangeTab(tab);
      if (!mounted ||
          _model.activeWorkbenchTab.value != tab ||
          _model.activeTaskName.value.isNotEmpty) {
        return false;
      }
    } else {
      await widget.onOpenTask(id, HomeTaskParameterEntrySource.tasks);
      if (!mounted || _model.activeTaskName.value != id) return false;
    }

    _redraw(() {
      _settings = id == '@settings';
      _tool = WorkbenchTool.fromId(id);
      if (_tool != null) {
        _toolKeys.putIfAbsent(_tool!, () => GlobalKey<WindowsToolPaneState>());
      }
      if (!_DesktopWorkbenchState._fixed.contains(id) && !_tabs.contains(id)) {
        _tabs.add(id);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_tabScroll.hasClients) return;
      final index = _tabs.indexOf(id);
      final target = index < 0 ? 0.0 : 324.0 + index * 156;
      final pos = _tabScroll.position;
      if (target < pos.pixels ||
          target + (index < 0 ? 324 : 156) >
              pos.pixels + pos.viewportDimension) {
        _tabScroll.jumpTo(target.clamp(0.0, pos.maxScrollExtent));
      }
    });
    return true;
  }

  Future<void> _close(String id) async {
    final i = _tabs.indexOf(id);
    if (i < 0) return;
    final script = _model.activeScriptName.value;
    final tool = WorkbenchTool.fromId(id);
    if (tool != null &&
        !(await _toolKeys[tool]?.currentState?.confirmClose() ?? true)) {
      return;
    }
    if (!mounted) return;
    final key = (script, id);
    final editor = _editors[key];
    if (editor != null) {
      if (editor.isSavingDraft.value) return;
      if (editor.hasDraftChanges) {
        final discard = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(I18n.argsDiscardChanges.tr),
            content: Text('$script / ${id.tr}\n${I18n.argsUnsavedPrompt.tr}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(I18n.cancel.tr),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(I18n.confirm.tr),
              ),
            ],
          ),
        );
        if (discard != true ||
            !mounted ||
            script != _model.activeScriptName.value) {
          return;
        }
      }
    }
    if (_current == id) {
      final next = i + 1 < _tabs.length
          ? _tabs[i + 1]
          : i > 0
          ? _tabs[i - 1]
          : '@home';
      if (!await _navigate(next) || !mounted) return;
    }
    _redraw(() {
      if (tool != null) {
        _toolKeys.remove(tool);
        for (final entry in _layouts.values) {
          entry.tabs.remove(id);
          entry.back.remove(id);
          entry.forward.remove(id);
        }
      }
      _editors.remove(key);
      _tabs.remove(id);
      _back.removeWhere((v) => v == id);
      _forward.removeWhere((v) => v == id);
    });
  }

  Widget _windows(BuildContext context) {
    final base = Theme.of(context);
    final controls = desktopControls(base);
    final bg = controls.colorScheme.surface;
    final theme = desktopWorkbenchTheme(controls);
    return Theme(
      data: theme,
      child: Material(
        color: bg,
        child: LayoutBuilder(
          builder: (ctx, c) => Obx(() {
            final s = _model.activeScriptModel;
            final drag = _model.activeDragPayload.value != null;
            final side = (!_hideSide || drag);
            // Keep editors, list state and stream subscriptions mounted across pointer samples.
            final scripts = _model.orderedScripts;
            const savedWidth = kHomeWorkbenchDefaultCollectionWidth;
            if (!_DesktopWorkbenchState._fixed.contains(_current) &&
                !_tabs.contains(_current)) {
              _tabs.add(_current);
            }
            final main = RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_tool == null) _surface(s),
                  for (final entry in _toolKeys.entries)
                    Offstage(
                      key: ValueKey(entry.key),
                      offstage: _tool != entry.key,
                      child: ExcludeFocus(
                        excluding: _tool != entry.key,
                        child: WindowsToolPane(
                          key: entry.value,
                          tool: entry.key,
                        ),
                      ),
                    ),
                ],
              ),
            );
            final tabs = _tabBar(ctx);
            final catalog = s == null
                ? null
                : RepaintBoundary(child: _catalog(ctx, s));
            final logPanel = s == null
                ? null
                : RepaintBoundary(
                    child: LogCenterPanel(
                      scriptName: s.name,
                      initialTab: _requestedLog,
                    ),
                  );
            return ListenableBuilder(
              listenable: _resizeTick,
              builder: (_, _) {
                final width = (_dockWidth ?? savedWidth)
                    .clamp(170.0, math.max(170.0, c.maxWidth - 112))
                    .toDouble();
                final short = c.maxHeight < 410;
                final logs = _logs ?? c.maxHeight > 570;
                final h = _logHeight
                    .clamp(68.0, math.max(68.0, c.maxHeight - 108))
                    .toDouble();
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 43, child: _rail(ctx, short)),
                    const VerticalDivider(width: 1),
                    if (side) ...[
                      SizedBox(
                        width: width,
                        child: _viewport(
                          242,
                          c.maxHeight,
                          _sidebar(ctx, s, c.maxHeight, drag, scripts, catalog),
                        ),
                      ),
                      DockGrip(
                        key: const ValueKey('sidebar-grip'),
                        vertical: true,
                        onMove: (p) {
                          final local = (ctx.findRenderObject()! as RenderBox)
                              .globalToLocal(p);
                          _resize(
                            () => _dockWidth = (local.dx - 48).clamp(
                              170.0,
                              math.min(
                                520.0,
                                math.max(170.0, c.maxWidth - 112),
                              ),
                            ),
                          );
                        },
                        onEnd: _saveLayout,
                        onReset: () {
                          _redraw(() => _dockWidth = null);
                          _saveLayout();
                        },
                      ),
                    ],
                    Expanded(
                      key: const ValueKey('dock-main'),
                      child: Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: 39,
                            child: tabs,
                          ),
                          const Divider(height: 1),
                          Expanded(child: main),
                          if (logPanel != null) ...[
                            if (logs)
                              DockGrip(
                                key: const ValueKey('logs-grip'),
                                vertical: false,
                                onMove: (p) {
                                  final local =
                                      (ctx.findRenderObject()! as RenderBox)
                                          .globalToLocal(p);
                                  _resize(
                                    () => _logHeight =
                                        (c.maxHeight - local.dy - 4).clamp(
                                          68.0,
                                          math.max(68.0, c.maxHeight - 108),
                                        ),
                                  );
                                },
                                onEnd: _saveLayout,
                                onReset: () {
                                  _redraw(() => _logHeight = 200);
                                  _saveLayout();
                                },
                              ),
                            if (logs)
                              SizedBox(
                                height: h,
                                child: _viewport(
                                  520,
                                  155,
                                  Stack(
                                    children: [
                                      Positioned.fill(
                                        right: 36,
                                        child: logPanel,
                                      ),
                                      Positioned(
                                        right: 0,
                                        top: 3,
                                        child: _icon(
                                          '收起日志',
                                          Icons.expand_more,
                                          () => _redraw(() => _logs = false),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              _viewportBar(),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          }),
        ),
      ),
    );
  }

  Widget _viewportBar() => SizedBox(
    height: 36,
    child: ListView(
      primary: false,
      scrollDirection: Axis.horizontal,
      children: [
        for (final tab in ScriptLogBrowserTab.values)
          TextButton.icon(
            onPressed: () {
              _redraw(() {
                _requestedLog = tab;
                _logs = true;
              });
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _requestedLog = null;
              });
            },
            icon: Icon(
              tab == ScriptLogBrowserTab.info
                  ? Icons.terminal
                  : Icons.error_outline,
              size: 16,
            ),
            label: Text(tab == ScriptLogBrowserTab.info ? '运行日志' : '错误'),
          ),
        _icon('展开日志', Icons.expand_less, () => _redraw(() => _logs = true)),
      ],
    ),
  );
  Widget _icon(String label, IconData icon, VoidCallback? tap) => IconButton(
    tooltip: label,
    onPressed: tap,
    icon: Icon(icon, size: 18),
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 32, height: 32),
  );
  Widget _rail(BuildContext ctx, bool short) {
    final tools = [
      _icon('实例与任务', Icons.layers_outlined, () => _command('side')),
      _icon('搜索任务', Icons.search, () {
        _redraw(() {
          _hideSide = false;
          _expandInstances = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocus.requestFocus();
        });
      }),
      for (final enable in [true, false])
        _icon(
          enable ? '全部启动' : '全部停止',
          enable ? Icons.play_circle_outline : Icons.power_settings_new,
          () => _power(ctx, enable),
        ),
      for (final tool in WorkbenchTool.values)
        _icon(tool.label, tool.icon, () => _go(tool.id)),
      if (Get.isRegistered<IllustrationService>())
        _icon('壁画', Icons.image_outlined, () {
          final service = Get.find<IllustrationService>();
          service.setEnabled(!service.enabled.value);
        }),
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            primary: false,
            padding: EdgeInsets.zero,
            children: tools,
          ),
        ),
        if (Get.isRegistered<ThemeService>())
          _icon(
            '切换主题',
            Theme.of(ctx).brightness == Brightness.dark
                ? Icons.light_mode
                : Icons.dark_mode,
            () => Get.find<ThemeService>().switchTheme(),
          ),
        _icon('设置', Icons.settings_outlined, () => _go('@settings')),
      ],
    );
  }

  Future<void> _power(BuildContext ctx, bool enable) async {
    final scripts = _model.orderedScripts
        .where((s) => (s.state.value == ScriptState.running) != enable)
        .toList();
    if (scripts.isEmpty) return;
    final verb = enable ? '启动' : '停止';
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: Text('$verb全部实例'),
        content: SingleChildScrollView(
          child: Text(scripts.map((s) => s.name).join('、')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(verb),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    for (final s in scripts) {
      if (enable) {
        await Get.find<ScriptService>().startScript(s.name);
      } else {
        await Get.find<ScriptService>().stopScript(s.name);
      }
    }
  }

  Widget _sidebar(
    BuildContext ctx,
    ScriptModel? script,
    double height,
    bool drag,
    List<ScriptModel> scripts,
    Widget? catalog,
  ) {
    final compact =
        _instanceHeight == null &&
        ((height < 490) != _expandInstances) &&
        !drag;
    final list = compact && script != null ? [script] : scripts;
    final limit = math.max(48.0, height - 133);
    final extent = drag
        ? math.min(list.length * 48.0, height - 46)
        : (_instanceHeight ??
                  (compact ? 48.0 : math.min(list.length * 48.0, height * .36)))
              .clamp(0.0, limit)
              .toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 34,
          child: Row(
            children: [
              _icon(
                '展开实例',
                compact ? Icons.chevron_right : Icons.expand_more,
                () => _redraw(() {
                  _instanceHeight = null;
                  _expandInstances = !compact == (height < 490);
                  _saveLayout();
                }),
              ),
              const Expanded(child: Text('实例管理')),
              Obx(() {
                final enabled = _model.isLinkModeEnabled.value;
                final colors = Theme.of(ctx).colorScheme;
                return IconButton(
                  key: const ValueKey('instance-link-toggle'),
                  tooltip: enabled
                      ? I18n.closeTheLinker.tr
                      : I18n.turnOnTheLinker.tr,
                  onPressed: _model.toggleLinkMode,
                  isSelected: enabled,
                  icon: const Icon(Icons.link_rounded, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: enabled ? colors.primaryContainer : null,
                    foregroundColor: enabled ? colors.onPrimaryContainer : null,
                  ),
                );
              }),
              _icon(
                '新增脚本',
                Icons.add,
                widget.loadingAddScript ? null : widget.onAddScript,
              ),
              _icon(
                '刷新',
                Icons.refresh,
                widget.refreshingScripts ? null : widget.onRefreshScripts,
              ),
              _icon('管理脚本', Icons.tune, _manageScripts),
            ],
          ),
        ),
        SizedBox(
          height: extent,
          child: ListView.builder(
            controller: _instances,
            itemExtent: 48,
            itemCount: list.length,
            itemBuilder: (ctx, i) {
              final s = list[i];
              return Obx(() {
                final running = s.state.value == ScriptState.running;
                final linking = _model.isLinkModeEnabled.value;
                final linked = _model.isScriptLinked(s.name);
                final active = s.name == _model.activeScriptName.value;
                final pending = _model.isDragCopyPendingFor(s.name);
                final colors = Theme.of(ctx).colorScheme;
                return DragTarget<ConfigDragPayload>(
                  key: ValueKey('instance-${s.name}'),
                  onWillAcceptWithDetails: (d) =>
                      d.data.canDropOn(s.name) && !pending,
                  onMove: (d) {
                    if (!_instances.hasClients) return;
                    final box =
                        Scrollable.of(ctx).context.findRenderObject()
                            as RenderBox;
                    final y = box.globalToLocal(d.offset).dy;
                    final pos = _instances.position;
                    final change = y < 9
                        ? -8
                        : y > box.size.height - 9
                        ? 8
                        : 0;
                    if (change != 0) {
                      _instances.jumpTo(
                        (pos.pixels + change).clamp(0.0, pos.maxScrollExtent),
                      );
                    }
                  },
                  onAcceptWithDetails: (d) async {
                    _model.clearConfigDrag();
                    await _model.acceptConfigDrag(
                      payload: d.data,
                      destinationConfig: s.name,
                    );
                  },
                  builder: (c, candidates, _) => Material(
                    color: candidates.isNotEmpty
                        ? colors.primary.withValues(alpha: .32)
                        : active
                        ? colors.primaryContainer.withValues(alpha: 1)
                        : colors.surface,
                    child: InkWell(
                      onTap: () async {
                        await widget.onActivateScript(s.name);
                        if (mounted) {
                          _redraw(() {
                            _selectedDate = null;
                            _inspected = null;
                            _expandInstances = false;
                          });
                        }
                      },
                      child: Row(
                        children: [
                          const SizedBox(width: 12),
                          if (linking)
                            Checkbox(
                              value: linked,
                              onChanged: (v) =>
                                  _model.setScriptLinked(s.name, v ?? false),
                            )
                          else
                            const Icon(
                              Icons.desktop_windows_outlined,
                              size: 16,
                            ),
                          const SizedBox(width: 10),
                          ConfigStateIndicator(
                            state: _model.scriptStateFor(s),
                            size: 9,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                ConfigCollectionTaskPreview(
                                  key: ValueKey('instance-task-${s.name}'),
                                  script: s,
                                  compact: true,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            pending
                                ? '复制中'
                                : running
                                ? '运行中'
                                : s.state.value == ScriptState.warning
                                ? '异常终止'
                                : '未运行',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                          _icon(
                            running ? '停止' : '启动',
                            Icons.power_settings_new,
                            pending
                                ? null
                                : () => widget.onTogglePower(s.name, !running),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              });
            },
          ),
        ),
        DockGrip(
          key: const ValueKey('instances-grip'),
          vertical: false,
          onMove: (p) {
            final local = (ctx.findRenderObject()! as RenderBox).globalToLocal(
              p,
            );
            _resize(() => _instanceHeight = (local.dy - 38).clamp(0.0, limit));
          },
          onEnd: _saveLayout,
          onReset: () {
            _redraw(() {
              _instanceHeight = null;
              _expandInstances = false;
            });
            _saveLayout();
          },
        ),
        if (catalog != null) Expanded(child: _viewport(242, 226, catalog)),
      ],
    );
  }

  Widget _tabBar(BuildContext ctx) {
    final current = _current;
    final colors = Theme.of(ctx).colorScheme;
    Widget item(String id, int? i) {
      final selected = current == id;
      final label = switch (id) {
        '@home' => '任务总览',
        '@stats' => '统计',
        '@analysis' => '分析',
        '@settings' => '设置',
        _ => WorkbenchTool.fromId(id)?.label ?? id.tr,
      };
      final icon = switch (id) {
        '@home' => Icons.format_list_bulleted,
        '@stats' => Icons.bar_chart,
        '@analysis' => Icons.insights,
        '@settings' => Icons.settings_outlined,
        _ => WorkbenchTool.fromId(id)?.icon ?? Icons.tune,
      };
      return InkWell(
        onTap: () => _go(id),
        child: Container(
          key: ValueKey('tab-frame-$id'),
          height: 39,
          width: i == null ? 108 : 156,
          padding: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            color: selected ? colors.surfaceContainerLow : null,
            border: Border(
              right: BorderSide(color: colors.outlineVariant),
              bottom: BorderSide(
                width: 2,
                color: selected ? colors.primary : Colors.transparent,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_editors[(_model.activeScriptName.value, id)]
                  case final editor?)
                Obx(
                  () => editor.hasDraftChanges
                      ? const Icon(Icons.circle, size: 7)
                      : const SizedBox.shrink(),
                ),
              if (i != null) _icon('关闭 $label', Icons.close, () => _close(id)),
            ],
          ),
        ),
      );
    }

    Widget movable(String id, int index) => DragTarget<String>(
      key: ValueKey('movable-$id'),
      onWillAcceptWithDetails: (d) => d.data != id && _tabs.contains(d.data),
      onAcceptWithDetails: (d) => _redraw(() {
        final from = _tabs.indexOf(d.data), to = _tabs.indexOf(id);
        if (from < 0 || to < 0) return;
        _tabs.insert(to, _tabs.removeAt(from));
      }),
      builder: (context, over, _) => Draggable<String>(
        data: id,
        axis: Axis.horizontal,
        onDragUpdate: (e) {
          if (!_tabScroll.hasClients) return;
          final box =
              _tabScroll.position.context.storageContext.findRenderObject()
                  as RenderBox;
          final x = box.globalToLocal(e.globalPosition).dx;
          final step = x < 22
              ? -12
              : x > box.size.width - 22
              ? 12
              : 0;
          if (step != 0) {
            _tabScroll.jumpTo(
              (_tabScroll.offset + step).clamp(
                0.0,
                _tabScroll.position.maxScrollExtent,
              ),
            );
          }
        },
        feedback: Material(
          elevation: 2,
          color: colors.surface,
          child: IgnorePointer(child: item(id, index)),
        ),
        childWhenDragging: SizedBox(
          width: 156,
          child: ColoredBox(color: colors.surfaceContainerLow),
        ),
        child: ColoredBox(
          color: over.isEmpty ? Colors.transparent : colors.secondaryContainer,
          child: item(id, index),
        ),
      ),
    );
    return SingleChildScrollView(
      controller: _tabScroll,
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final id in _DesktopWorkbenchState._fixed) item(id, null),
          for (final (index, id) in _tabs.indexed) movable(id, index),
        ],
      ),
    );
  }

  Widget _viewport(double minWidth, double minHeight, Widget child) =>
      LayoutBuilder(
        builder: (ctx, c) {
          return SingleChildScrollView(
            primary: false,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: math.max(c.maxWidth, minWidth),
              height: c.maxHeight,
              child: SingleChildScrollView(
                primary: false,
                child: SizedBox(
                  height: math.max(c.maxHeight, minHeight),
                  child: child,
                ),
              ),
            ),
          );
        },
      );
  void _inspect(BuildContext context, ScriptModel s, String name) {
    _redraw(() {
      _inspected = name;
      _details = true;
    });
    if (!_lastWide) _showDetails(s);
  }

  void _toggleDetails(BuildContext context, ScriptModel s) {
    if (!_lastWide) {
      _showDetails(s);
      return;
    }
    _redraw(() => _details = !_details);
  }

  void _showDetails(ScriptModel s) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: SizedBox(
          width: 340,
          height: 395,
          child: SingleChildScrollView(child: _detailPane(ctx, s, true)),
        ),
      ),
    );
  }

  Widget _detailPane(BuildContext ctx, ScriptModel s, bool popup) => Obx(() {
    final items = [
      s.runningTask.value,
      ...s.pendingTaskList,
      ...s.waitingTaskList,
    ].where((t) => t.taskName.value.isNotEmpty).toList();
    final item =
        items.where((t) => t.taskName.value == _inspected).firstOrNull ??
        items.firstOrNull;
    final name = item?.taskName.value ?? '';
    final canSchedule =
        name.isNotEmpty &&
        !_model.isBulkQuickScheduling &&
        _model.canQuickScheduleTask(s, name);
    void dismiss() {
      if (popup) {
        Navigator.pop(ctx);
      } else {
        _redraw(() => _details = false);
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('任务详情')),
                    _icon('关闭', Icons.close, dismiss),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name.isEmpty ? '暂无任务' : name.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                    ),
                    if (name.isNotEmpty && _model.canQuickScheduleTask(s, name))
                      Switch(
                        value: _model.enabledTaskNamesFor(s).contains(name),
                        onChanged: (enable) async {
                          await _model.quickToggleTaskEnabled(
                            scriptName: s.name,
                            taskName: name,
                            enable: enable,
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('下次运行', style: Theme.of(ctx).textTheme.bodySmall),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: item == null
                              ? const Text('—')
                              : item.nextRun.value.isEmpty
                              ? const Text('正在运行')
                              : Tooltip(
                                  message: item.nextRun.value,
                                  child: DateTimePicker(
                                    value: item.nextRun.value,
                                    displayText: item.nextRun.value
                                        .replaceFirst(RegExp(r'^\d{4}-'), ''),
                                    onChange: (value) =>
                                        widget.onSetNextRun(name, value),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (name.isNotEmpty)
                  _ScheduleFields(
                    key: ValueKey((s.name, name, item?.nextRun.value)),
                    script: s.name,
                    name: name,
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: name.isEmpty
                          ? null
                          : () {
                              if (popup) dismiss();
                              _go(name);
                            },
                      child: const Text('任务配置'),
                    ),
                    const Spacer(),
                    _icon(
                      '快速启动',
                      Icons.flash_on_rounded,
                      canSchedule ? () => widget.onQuickRun(name) : null,
                    ),
                    _icon(
                      '延迟',
                      Icons.schedule_rounded,
                      canSchedule ? () => widget.onQuickWait(name) : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 145,
          child: TaskDateDistribution(
            script: s,
            selectedDate: _selectedDate,
            onSelected: (date) {
              _redraw(() => _selectedDate = date);
              if (popup) dismiss();
            },
          ),
        ),
      ],
    );
  });
  Widget _surface(ScriptModel? s) {
    final current = _current;
    Widget content;
    if (_settings) {
      content = _viewport(610, 440, const SettingsView(standalone: false));
    } else if (s == null) {
      content = _empty();
    } else if (current == '@stats') {
      content = _viewport(650, 440, const ScriptStatisticsPanel());
    } else if (current == '@analysis') {
      content = _viewport(650, 440, ScriptAnalysisPanel(scriptName: s.name));
    } else if (current != '@home') {
      content = _viewport(
        580,
        420,
        Padding(
          padding: const EdgeInsets.all(10),
          child: TaskParameterPanel(
            key: ValueKey((s.name, current)),
            editor: _editors.putIfAbsent((s.name, current), ArgsController.new),
            controller: _model,
            scriptModel: s,
            onBack: () => _go('@home'),
          ),
        ),
      );
    } else {
      content = LayoutBuilder(
        builder: (ctx, c) {
          _lastWide = c.maxWidth >= 680;
          final wide = _lastWide && _details;
          final compact = c.maxHeight < 390;
          return _viewport(
            540,
            wide
                ? 380
                : compact
                ? 240
                : 394,
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      if (!compact)
                        Obx(() => _summary(s))
                      else
                        SizedBox(
                          height: 40,
                          child: Row(
                            children: [
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  s.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                child: ConfigCollectionTaskPreview(script: s),
                              ),
                              _icon('调整计划', Icons.tune, _manageScripts),
                              _icon(
                                '启动或停止',
                                Icons.power_settings_new,
                                () => widget.onTogglePower(
                                  s.name,
                                  s.state.value != ScriptState.running,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Expanded(child: Obx(() => _tasks(ctx, s))),
                    ],
                  ),
                ),
                if (wide)
                  SizedBox(
                    width: (c.maxWidth * .29).clamp(236.0, 310.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: Theme.of(ctx).dividerColor),
                        ),
                      ),
                      child: SingleChildScrollView(
                        primary: false,
                        child: _detailPane(ctx, s, false),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );
    }
    if (!Get.isRegistered<IllustrationService>()) return content;
    return ClipRect(
      child: IllustrationBackdrop(
        service: Get.find<IllustrationService>(),
        child: content,
      ),
    );
  }
}

class _ScheduleFields extends StatefulWidget {
  const _ScheduleFields({
    required super.key,
    required this.script,
    required this.name,
  });
  final String script, name;
  @override
  State<_ScheduleFields> createState() => _ScheduleFieldsState();
}

class _ScheduleFieldsState extends State<_ScheduleFields> {
  late final _request = ApiClient().getScriptTask(
    widget.script,
    widget.name,
    fresh: true,
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _request,
    builder: (context, snapshot) {
      final rows = snapshot.data?['scheduler'];
      if (rows is! List) return const SizedBox.shrink();
      final fields = {
        for (final row in rows.whereType<Map>()) row['name']: row['value'],
      };
      return Column(
        children: [
          for (final entry in const {
            'success_interval': '成功间隔',
            'priority': '优先级',
          }.entries)
            if (fields[entry.key] != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Text(
                      entry.value,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        fields[entry.key].toString(),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      );
    },
  );
}
