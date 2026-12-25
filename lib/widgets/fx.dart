import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';

/// Looping effects (backdrop, shimmer, pulses). Widget tests switch them off.
bool ambientMotion = true;

bool _still(BuildContext context) => !ambientMotion || MediaQuery.disableAnimationsOf(context);

/// A value running 0..1 for as long as the widget is shown.
class Loop extends StatefulWidget {
  const Loop({super.key, required this.period, required this.builder, this.reverse = false});
  final Duration period;
  final bool reverse;
  final Widget Function(BuildContext, double) builder;
  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: widget.reverse);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: _controller, builder: (context, _) => widget.builder(context, _controller.value));
}

/// Slowly drifting stadium lights behind every screen.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: Loop(
                period: const Duration(seconds: 16),
                reverse: true,
                builder: (context, v) => CustomPaint(painter: _Lights(Curves.easeInOut.transform(v)))),
          ),
        ),
        child,
      ]);
}

class _Lights extends CustomPainter {
  _Lights(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ink);
    void glow(Offset center, double radius, Color color) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(center, radius,
          Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(rect));
    }

    final w = size.width, h = size.height;
    glow(Offset(w * (0.05 + 0.35 * v), h * 0.02), w * 0.95, accent.withValues(alpha: 0.20));
    glow(Offset(w * (1.05 - 0.25 * v), h * (0.30 + 0.12 * v)), w * 0.80, violet.withValues(alpha: 0.16));
    glow(Offset(w * (0.20 + 0.20 * v), h * (0.92 - 0.08 * v)), w * 0.90, aqua.withValues(alpha: 0.10));

    // Faint pitch markings.
    final pitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.035);
    canvas.drawCircle(Offset(w / 2, h * 0.46), w * 0.34, pitch);
    canvas.drawLine(Offset(0, h * 0.46), Offset(w, h * 0.46), pitch);
    canvas.drawRect(Rect.fromLTWH(w * 0.2, -1, w * 0.6, h * 0.11), pitch);
    canvas.drawRect(Rect.fromLTWH(w * 0.2, h * 0.89, w * 0.6, h * 0.12), pitch);
  }

  @override
  bool shouldRepaint(_Lights old) => old.v != v;
}

/// Sinks a little under the finger and answers with a light tap.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.label, this.scale = 0.95});
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final double scale;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (widget.onTap != null && mounted && down != _down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: widget.onTap != null,
        label: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          onTap: widget.onTap == null
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  widget.onTap!();
                },
          child: AnimatedScale(
            scale: _down ? widget.scale : 1,
            duration: Duration(milliseconds: _down ? 90 : 380),
            curve: _down ? Curves.easeOut : Curves.elasticOut,
            child: widget.child,
          ),
        ),
      );
}

/// Fades and rises into place; later items start later.
class Appear extends StatefulWidget {
  const Appear({super.key, required this.child, this.order = 0});
  final Widget child;
  final int order;
  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final int _wait = math.min(widget.order, 8) * 70;
  late final _controller = AnimationController(vsync: this, duration: Duration(milliseconds: _wait + 520))
    ..forward();
  late final _curve = CurvedAnimation(
      parent: _controller, curve: Interval(_wait / (_wait + 520), 1, curve: Curves.easeOutCubic));

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FadeTransition(
      opacity: _curve,
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, 26 * (1 - _curve.value)), child: child),
        child: widget.child,
      ),
    );
  }
}

/// Frosted card with a lit edge.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.glow});
  final Widget child;
  final EdgeInsets padding;
  final Color? glow;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                  color: (glow ?? Colors.black).withValues(alpha: glow == null ? 0.35 : 0.28),
                  blurRadius: glow == null ? 18 : 34,
                  spreadRadius: -6,
                  offset: const Offset(0, 12)),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.all(1),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    (glow ?? Colors.white).withValues(alpha: glow == null ? 0.16 : 0.75),
                    Colors.white.withValues(alpha: 0.04),
                    (glow ?? Colors.white).withValues(alpha: glow == null ? 0.07 : 0.35),
                  ]),
            ),
            child: Container(
              width: double.infinity,
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(23),
                gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xEB142038), Color(0xF00B1223)]),
              ),
              child: child,
            ),
          ),
        ),
      );
}

enum ButtonTone { primary, light, ghost, danger }

class AppButton extends StatelessWidget {
  const AppButton(this.label, {super.key, this.onTap, this.icon, this.leading, this.tone = ButtonTone.primary});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Widget? leading;
  final ButtonTone tone;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      ButtonTone.primary => accentOn,
      ButtonTone.light => Colors.black,
      ButtonTone.ghost => paper,
      ButtonTone.danger => bad,
    };
    return Pressable(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.45 : 1,
        duration: const Duration(milliseconds: 200),
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: tone == ButtonTone.primary ? accentGradient : null,
            color: switch (tone) {
              ButtonTone.light => Colors.white,
              ButtonTone.ghost => const Color(0x14FFFFFF),
              ButtonTone.danger => const Color(0x1AFF6B6B),
              ButtonTone.primary => null,
            },
            border: tone == ButtonTone.ghost ? Border.all(color: const Color(0x24FFFFFF)) : null,
            boxShadow: tone == ButtonTone.primary
                ? const [BoxShadow(color: Color(0x6619E6A5), blurRadius: 24, spreadRadius: -8, offset: Offset(0, 10))]
                : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            if (icon != null) ...[Icon(icon, size: 22, color: color), const SizedBox(width: 8)],
            Flexible(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A row of choices with a highlight that glides to the selected one.
class Chips extends StatelessWidget {
  const Chips({super.key, required this.entries, required this.selected, required this.onSelected});
  final Map<String, String> entries;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [
          for (final entry in entries.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Pressable(
                onTap: () => onSelected(entry.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    gradient: LinearGradient(
                        colors: selected == entry.key
                            ? const [accent, aqua]
                            : const [Color(0x12FFFFFF), Color(0x0AFFFFFF)]),
                    border: Border.all(
                        color: selected == entry.key ? Colors.transparent : const Color(0x1FFFFFFF)),
                    boxShadow: [
                      BoxShadow(
                          color: accent.withValues(alpha: selected == entry.key ? 0.35 : 0),
                          blurRadius: 18,
                          spreadRadius: -6,
                          offset: const Offset(0, 8))
                    ],
                  ),
                  child: Text(entry.value,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: selected == entry.key ? accentOn : paperDim)),
                ),
              ),
            ),
        ]),
      );
}

/// A number that counts up to its value.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, required this.style});
  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Text('${v.round()}', style: style),
      );
}

/// Placeholder cards with a passing light while data loads.
class Skeleton extends StatelessWidget {
  const Skeleton({super.key, this.count = 3, this.height = 150});
  final int count;
  final double height;

  @override
  Widget build(BuildContext context) => Loop(
        period: const Duration(milliseconds: 1400),
        builder: (context, v) => Column(children: [
          for (var i = 0; i < count; i++)
            Container(
              height: height,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment(-3 + 6 * v, -0.3),
                  end: Alignment(-1 + 6 * v, 0.3),
                  colors: const [Color(0xB310192E), Color(0xE61E2C4C), Color(0xB310192E)],
                ),
              ),
            ),
        ]),
      );
}

/// Time left until [to], ticking.
class Countdown extends StatefulWidget {
  const Countdown(this.to, {super.key, required this.style});
  final DateTime to;
  final TextStyle style;
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer; // starts ticking
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var left = widget.to.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    final clock = '${two(left.inHours % 24)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
    return Text(left.inDays > 0 ? '${left.inDays}d $clock' : clock,
        style: widget.style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]));
  }
}

/// A blurred, springy confirmation dialog. True when confirmed.
Future<bool> confirm(BuildContext context,
    {required String title,
    required String body,
    required String yes,
    required String no,
    bool danger = false}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: no,
    barrierColor: const Color(0x99000000),
    transitionDuration: const Duration(milliseconds: 320),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10 * animation.value, sigmaY: 10 * animation.value),
        child: FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(curved), child: child)),
      );
    },
    pageBuilder: (context, _, _) => Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Material(
          type: MaterialType.transparency,
          child: Glass(
            padding: const EdgeInsets.all(22),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: display(22)),
              const SizedBox(height: 10),
              Text(body, style: const TextStyle(color: paperDim, height: 1.45)),
              const SizedBox(height: 20),
              AppButton(yes,
                  tone: danger ? ButtonTone.danger : ButtonTone.primary, onTap: () => Navigator.pop(context, true)),
              const SizedBox(height: 8),
              AppButton(no, tone: ButtonTone.ghost, onTap: () => Navigator.pop(context, false)),
            ]),
          ),
        ),
      ),
    ),
  );
  return result ?? false;
}

void toast(BuildContext context, String text, {bool good = false}) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(SnackBar(
      duration: const Duration(seconds: 2),
      content: Row(children: [
        Icon(good ? Icons.check_circle_rounded : Icons.info_rounded, color: good ? accent : gold, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ])));

class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, [this.subtitle, Key? key]) : super(key: key);
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Appear(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20, top: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: display(34)),
            if (subtitle != null)
              Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(subtitle!, style: const TextStyle(color: paperDim, height: 1.4))),
          ]),
        ),
      );
}
