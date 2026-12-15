import 'package:flutter/material.dart';
import 'package:oasx/utils/platform_utils.dart';

ThemeData desktopControls(ThemeData base, {bool translucent = false}) {
  if (!PlatformUtils.isWindows) return base;
  final dark = base.brightness == Brightness.dark;
  final bg = dark ? const Color(0xff111213) : Colors.white;
  final muted = dark ? const Color(0xff1b1d1f) : const Color(0xfff5f7f8);
  final edge = dark ? const Color(0xff363a3e) : const Color(0xffdce2e6);
  final active = dark ? const Color(0xff33393d) : const Color(0xffe8edef);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff507183),
        brightness: base.brightness,
      ).copyWith(
        surface: bg,
        surfaceTint: Colors.transparent,
        outlineVariant: edge,
        surfaceContainerLowest: bg,
        surfaceContainerLow: muted,
        surfaceContainer: muted,
        surfaceContainerHigh: active,
        surfaceContainerHighest: active,
        primary: dark ? const Color(0xffbad0da) : const Color(0xff486473),
        primaryContainer: active,
        secondaryContainer: active,
      );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(6),
    side: BorderSide(color: edge),
  );
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    cardColor: bg,
    dividerColor: edge,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      shape: shape,
      color: bg,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: bg,
      shape: shape,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: bg.withValues(alpha: translucent ? .82 : 1),
      surfaceTintColor: Colors.transparent,
      shape: shape,
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(4)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(color: scheme.outline.withValues(alpha: .55)),
      ),
    ),
    visualDensity: VisualDensity.compact,
  );
}

class DesktopDialog extends StatelessWidget {
  const DesktopDialog({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.width = 520,
    this.actions = const [],
    this.canClose = true,
  });
  final String title;
  final IconData icon;
  final Widget child;
  final double width;
  final List<Widget> actions;
  final bool canClose;
  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(16),
    child: SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: canClose
                      ? () => Navigator.of(context).pop()
                      : null,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.all(18),
              child: child,
            ),
          ),
          if (actions.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 6,
                children: actions,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Convert every pointer sample to the divider centre in global logical pixels.
/// The pointer's grab offset survives relayout and frame coalescing.
class DockGrip extends StatefulWidget {
  const DockGrip({
    super.key,
    required this.vertical,
    required this.onMove,
    required this.onReset,
    this.onEnd,
  });
  final bool vertical;
  final ValueChanged<Offset> onMove;
  final VoidCallback onReset;
  final VoidCallback? onEnd;
  @override
  State<DockGrip> createState() => _DockGripState();
}

class _DockGripState extends State<DockGrip> {
  bool hover = false;
  int? pointer;
  Offset grab = Offset.zero;
  void finish(PointerEvent e) {
    if (e.pointer != pointer) return;
    setState(() => pointer = null);
    widget.onEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final vertical = widget.vertical;
    final color = pointer == null && !hover
        ? Theme.of(context).dividerColor
        : Theme.of(context).colorScheme.primary;
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      cursor: vertical
          ? SystemMouseCursors.resizeColumn
          : SystemMouseCursors.resizeRow,
      child: GestureDetector(
        onDoubleTap: widget.onReset,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (pointer != null || e.buttons != 1) return;
            final box = context.findRenderObject()! as RenderBox;
            grab = e.position - box.localToGlobal(box.size.center(Offset.zero));
            setState(() => pointer = e.pointer);
          },
          onPointerMove: (e) {
            if (e.pointer == pointer) widget.onMove(e.position - grab);
          },
          onPointerUp: finish,
          onPointerCancel: finish,
          child: vertical
              ? VerticalDivider(
                  width: 8,
                  thickness: hover || pointer != null ? 2 : 1,
                  color: color,
                )
              : Divider(
                  height: 8,
                  thickness: hover || pointer != null ? 2 : 1,
                  color: color,
                ),
        ),
      ),
    );
  }
}
