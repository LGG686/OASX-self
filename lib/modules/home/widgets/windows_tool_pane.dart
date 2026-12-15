import 'dart:async';
import 'dart:convert';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:oasx/api/api_client.dart';

enum WorkbenchTool {
  capture('@capture', '截图工具', Icons.screenshot_monitor_outlined, 'annotator'),
  lineup('@lineup', '棋局阵容', Icons.grid_view_outlined, 'chesslineup');

  const WorkbenchTool(this.id, this.label, this.icon, this.route);
  final String id, label, route;
  final IconData icon;
  static WorkbenchTool? fromId(String id) =>
      values.where((t) => t.id == id).firstOrNull;
  Uri address(String base, bool dark) {
    final url = Uri.parse(base.contains('://') ? base : 'http://$base');
    if (!['http', 'https'].contains(url.scheme) || url.host.isEmpty) {
      throw const FormatException();
    }
    return url.replace(
      path: '/tool/$route',
      queryParameters: {
        'desktop': '1',
        'theme': dark ? 'dark' : 'light',
        // Reopen the latest HTML even if WebView2 cached the previous tool.
        // Static resources keep their own versioned URLs.
        'opened': DateTime.now().millisecondsSinceEpoch.toString(),
      },
      fragment: '',
    );
  }
}

class WindowsToolPane extends StatefulWidget {
  const WindowsToolPane({super.key, required this.tool});
  final WorkbenchTool tool;
  @visibleForTesting
  static Widget Function(WorkbenchTool)? preview;
  @override
  State<WindowsToolPane> createState() => WindowsToolPaneState();
}

class WindowsToolPaneState extends State<WindowsToolPane> {
  WebviewController? _web;
  StreamSubscription<dynamic>? _errors;
  bool _failed = false;
  bool? _dark;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (_dark == null) {
      _dark = dark;
      if (WindowsToolPane.preview == null) _open();
    } else if (_dark != dark) {
      _dark = dark;
      _web?.executeScript(
        "document.documentElement.dataset.theme='${dark ? 'dark' : 'light'}'",
      );
    }
  }

  Future<void> _open() async {
    final web = WebviewController();
    try {
      final uri = widget.tool.address(ApiClient().address, _dark!);
      await web.initialize();
      if (!mounted) {
        await web.dispose();
        return;
      }
      _web = web;
      _errors = web.onLoadError.listen((_) {
        if (mounted) setState(() => _failed = true);
      });
      setState(() {});
      await web.addScriptToExecuteOnDocumentCreated(_scrollBridge);
      if (mounted) await web.loadUrl(uri.toString());
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<bool> confirmClose() async {
    if (_web == null || _failed) return true;
    try {
      final dirty = await _web!.executeScript(
        "window.oasHasChanges?.() ?? false",
      );
      if (dirty == false) return true;
    } catch (_) {}
    if (!mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('关闭${widget.tool.label}？'),
            content: Text(
              widget.tool == WorkbenchTool.capture
                  ? '本次截图会话及未保存的标注将被清除。'
                  : '阵容尚未保存，关闭将放弃修改。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('关闭'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  void dispose() {
    _errors?.cancel();
    final web = _web;
    if (web != null) unawaited(_release(web));
    super.dispose();
  }

  Future<void> _release(WebviewController web) async {
    try {
      await web
          .executeScript('window.oasClose?.()')
          .timeout(const Duration(seconds: 1));
    } catch (_) {}
    await web.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (WindowsToolPane.preview != null) {
      return WindowsToolPane.preview!(widget.tool);
    }
    if (_failed) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('无法打开${widget.tool.label}，请检查 OAS 连接和 WebView2 运行环境。'),
              TextButton(
                onPressed: () async {
                  setState(() => _failed = false);
                  if (_web == null) {
                    await _open();
                  } else {
                    await _web!.reload();
                  }
                },
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }
    return _web == null
        ? const Center(child: CircularProgressIndicator())
        : LayoutBuilder(
            builder: (context, bounds) {
              void forward(Offset point, Offset delta) {
                if (bounds.biggest.isEmpty || delta == Offset.zero) return;
                final horizontal =
                    HardwareKeyboard.instance.isShiftPressed && delta.dx == 0;
                unawaited(
                  _web!.postWebMessage(
                    jsonEncode({
                      'type': 'oasx-scroll',
                      'x': point.dx / bounds.maxWidth,
                      'y': point.dy / bounds.maxHeight,
                      'dx': horizontal ? delta.dy : delta.dx,
                      'dy': horizontal ? 0 : delta.dy,
                    }),
                  ),
                );
              }

              return Listener(
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) {
                    forward(event.localPosition, event.scrollDelta);
                  }
                },
                onPointerPanZoomUpdate: (event) =>
                    forward(event.localPosition, -event.localPanDelta),
                child: Webview(_web!),
              );
            },
          );
  }
}

// The texture plugin forwards wheel events at (0, 0). Route each delta to
// the scrollable under the actual pointer, even at non-default display DPI.
const _scrollBridge = r'''
(() => {
  if (window !== window.top || !window.chrome?.webview) return;
  window.addEventListener('wheel', e => e.preventDefault(), {capture:true, passive:false});
  window.chrome.webview.addEventListener('message', ({data}) => {
    if (data?.type !== 'oasx-scroll') return;
    const hit = document.elementFromPoint(data.x * innerWidth, data.y * innerHeight);
    const modal = document.querySelector('dialog[open]');
    const start = modal?.id === 'oas-picker' ? modal.querySelector('.picker-list') : hit;
    for (const [axis, amount] of [['Y',data.dy], ['X',data.dx]]) {
      if (!amount) continue;
      const prop = axis === 'Y' ? 'scrollTop' : 'scrollLeft';
      const size = axis === 'Y' ? 'Height' : 'Width';
      for (let node = start; node; node = node.parentElement) {
        if (modal && !modal.contains(node)) break;
        const style = getComputedStyle(node);
        const root = node === document.scrollingElement;
        if (!root && !['auto','scroll','overlay'].includes(style['overflow'+axis])) continue;
        const limit = node['scroll'+size] - node['client'+size];
        if (limit > 0 && (amount > 0 ? node[prop] < limit - 0.5 : node[prop] > 0)) {
          node[prop] += amount;
          break;
        }
        if (['contain','none'].includes(style['overscrollBehavior'+axis])) break;
      }
    }
  });
})();
''';
