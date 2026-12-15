import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/service/illustration_service.dart';

/// The host supplies the visible content rectangle for each slide.
class IllustrationBackdrop extends StatefulWidget {
  const IllustrationBackdrop({
    super.key,
    required this.service,
    required this.child,
  });
  final IllustrationService service;
  final Widget child;
  @override
  State<IllustrationBackdrop> createState() => _BackdropState();
}

class _BackdropState extends State<IllustrationBackdrop> {
  IllustrationService get service => widget.service;
  Widget get child => widget.child;
  final _manual = ValueNotifier<Alignment?>(null);
  PointerDownEvent? _lastAltClick;

  void _resetOnDoubleClick(PointerDownEvent event) {
    if (!Platform.isWindows ||
        !HardwareKeyboard.instance.isAltPressed ||
        event.buttons != kPrimaryMouseButton) {
      _lastAltClick = null;
      return;
    }
    final previous = _lastAltClick;
    _lastAltClick = event;
    if (previous != null &&
        event.timeStamp - previous.timeStamp <= kDoubleTapTimeout &&
        (event.position - previous.position).distance <= kDoubleTapSlop) {
      _manual.value = null;
      _lastAltClick = null;
    }
  }

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  void _wheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent ||
        !Platform.isWindows ||
        !HardwareKeyboard.instance.isAltPressed) {
      return;
    }
    final horizontal = HardwareKeyboard.instance.isShiftPressed;
    final old = _manual.value ?? Alignment.center;
    final d = event.scrollDelta;
    _manual.value = Alignment(
      (old.x + (d.dx + (horizontal ? d.dy : 0)) / 480).clamp(-1.0, 1.0),
      (old.y + (horizontal ? 0 : d.dy) / 480).clamp(-1.0, 1.0),
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final theme = Theme.of(context);
    final path = service.hasBackground ? service.currentPicture : null;
    final interval = service.intervalSeconds.value;
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: path == null
                    ? const SizedBox.shrink()
                    : Opacity(
                        opacity: 1 - service.transparency.value / 100,
                        child: ValueListenableBuilder<Alignment?>(
                          valueListenable: _manual,
                          builder: (_, manual, _) => _IllustrationSlide(
                            manual: manual,
                            path: path,
                            intervalSeconds: interval,
                            onReady: service.restartPlayback,
                            onInvalid: service.rejectPicture,
                          ),
                        ),
                      ),
              ),
            ),
          ),
          Theme(
            data: path == null ? theme : illustrationSurfaceTheme(theme),
            child: child,
          ),
          // A childless translucent listener observes signals without winning the
          // hit test. The foreground still receives clicks, drags and focus.
          if (path != null && Platform.isWindows)
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerSignal: _wheel,
                onPointerDown: _resetOnDoubleClick,
              ),
            ),
        ],
      ),
    );
  });
}

/// Keep text/control colors intact while allowing the bottom image through.
ThemeData illustrationSurfaceTheme(ThemeData theme) {
  final colors = theme.colorScheme;
  return theme.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: colors.surface.withValues(alpha: .8),
    colorScheme: colors.copyWith(
      surfaceContainerLowest: colors.surfaceContainerLowest.withValues(
        alpha: .8,
      ),
      surfaceContainerLow: colors.surfaceContainerLow.withValues(alpha: .72),
      surfaceContainer: colors.surfaceContainer.withValues(alpha: .76),
      surfaceContainerHigh: colors.surfaceContainerHigh.withValues(alpha: .82),
      surfaceContainerHighest: colors.surfaceContainerHighest.withValues(
        alpha: .88,
      ),
    ),
    cardTheme: theme.cardTheme.copyWith(
      color: colors.surfaceContainerLow.withValues(alpha: .72),
      surfaceTintColor: Colors.transparent,
    ),
    appBarTheme: theme.appBarTheme.copyWith(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
    navigationRailTheme: theme.navigationRailTheme.copyWith(
      backgroundColor: colors.surface.withValues(alpha: .75),
    ),
    navigationBarTheme: theme.navigationBarTheme.copyWith(
      backgroundColor: colors.surface.withValues(alpha: .8),
    ),
  );
}

class _IllustrationSlide extends StatefulWidget {
  const _IllustrationSlide({
    required this.manual,
    required this.path,
    required this.intervalSeconds,
    required this.onReady,
    required this.onInvalid,
  });
  final Alignment? manual;
  final String path;
  final int intervalSeconds;
  final VoidCallback onReady;
  final ValueChanged<String> onInvalid;
  @override
  State<_IllustrationSlide> createState() => _IllustrationSlideState();
}

class _IllustrationSlideState extends State<_IllustrationSlide> {
  ImageProvider? _image;
  String? _shownPath;
  int _revision = 0;
  int _decodeWidth = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .ceil()
            .clamp(1, 1920);
    if (_decodeWidth != width) {
      _decodeWidth = width;
      _prepare();
    }
  }

  @override
  void didUpdateWidget(covariant _IllustrationSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _prepare();
  }

  Future<void> _prepare() async {
    final revision = ++_revision;
    final path = widget.path;
    final provider = ResizeImage.resizeIfNeeded(
      _decodeWidth,
      null,
      FileImage(File(path)),
    );
    var failed = false;
    await precacheImage(
      provider,
      context,
      onError: (_, __) {
        failed = true;
      },
    );
    if (!mounted || revision != _revision) return;
    if (failed) {
      widget.onInvalid(path);
      return;
    }
    setState(() {
      _image = provider;
      _shownPath = path;
    });
    widget.onReady();
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 800),
    layoutBuilder: (current, previous) => Stack(
      fit: StackFit.expand,
      children: [...previous, if (current != null) current],
    ),
    child: _image == null
        ? const SizedBox.expand()
        : PanningIllustration(
            key: ValueKey('$_shownPath:${widget.intervalSeconds}'),
            image: _image!,
            manual: widget.manual,
            duration: Duration(
              milliseconds: widget.intervalSeconds * 1000 - 1600,
            ),
          ),
  );
}

/// Pan along the overflow axis, keeping a minimum canvas in tiny viewports.
class PanningIllustration extends StatelessWidget {
  const PanningIllustration({
    super.key,
    this.manual,
    required this.image,
    required this.duration,
  });
  final Alignment? manual;
  final ImageProvider image;
  final Duration duration;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final both = c.maxWidth < 720 && c.maxHeight < 405;
      final width = both ? 720.0 : c.maxWidth;
      final height = both ? 405.0 : c.maxHeight;
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: duration,
        builder: (context, t, _) {
          final position =
              manual ??
              Alignment(2 * t - 1, both ? 1 - 4 * (t - .5).abs() : 2 * t - 1);
          return ClipRect(
            child: OverflowBox(
              alignment: position,
              minWidth: width,
              maxWidth: width,
              minHeight: height,
              maxHeight: height,
              child: Image(
                image: image,
                fit: BoxFit.cover,
                alignment: position,
                errorBuilder: (_, __, ___) => const SizedBox.expand(),
              ),
            ),
          );
        },
      );
    },
  );
}
