import 'package:flutter/material.dart';
import '../theme.dart';

/// Fait apparaître son enfant en fondu + léger glissement vers le haut.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final Duration delay, duration;
  final double dy;
  const FadeSlideIn(
      {super.key,
      required this.child,
      this.delay = Duration.zero,
      this.duration = const Duration(milliseconds: 450),
      this.dy = 18});

  @override
  Widget build(BuildContext context) {
    final total = duration + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      builder: (_, t, c) => Opacity(
          opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * dy), child: c)),
      child: child,
    );
  }
}

/// Enfant qui se réduit légèrement à l'appui.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Pressable({super.key, required this.child, this.onTap});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color color, fg;
  final IconData? icon;
  const PrimaryButton(this.label,
      {super.key, this.onTap, this.color = C.navy, this.fg = Colors.white, this.icon});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        height: 68,
        decoration: BoxDecoration(
          color: enabled ? null : C.border,
          gradient: enabled
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(color, Colors.white, 0.1)!, color])
              : null,
          borderRadius: BorderRadius.circular(26),
          boxShadow: enabled
              ? [BoxShadow(color: color.withValues(alpha: 0.32), blurRadius: 20, offset: const Offset(0, 8))]
              : null,
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, color: fg), const SizedBox(width: 12)],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  style: TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w700, color: enabled ? fg : Colors.white)),
            ),
          ),
        ]),
      ),
    );
  }
}

class RoundBack extends StatelessWidget {
  final Color bg;
  const RoundBack({super.key, this.bg = C.bg});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Pressable(
          onTap: () => Navigator.maybePop(context),
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: const Icon(Icons.chevron_left, color: C.navy, size: 30),
          ),
        ),
      );
}

class StatTile extends StatelessWidget {
  final String value, label;
  final bool center;
  const StatTile(this.value, this.label, {super.key, this.center = false});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(22)),
          child: Column(
              crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value,
                      style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w700, color: C.navy)),
                ),
                Text(label, style: const TextStyle(color: C.grey, fontSize: 15)),
              ]),
        ),
      );
}

class Bubble extends StatelessWidget {
  final String text;
  final bool light;
  const Bubble(this.text, {super.key, this.light = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        decoration: BoxDecoration(
          color: light ? Colors.white : C.navy,
          borderRadius: BorderRadius.circular(30),
          boxShadow: light
              ? const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 4))]
              : null,
        ),
        child: Text(text,
            style: TextStyle(
                color: light ? C.navy : Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
      );
}
