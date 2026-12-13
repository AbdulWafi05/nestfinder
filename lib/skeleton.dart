// Skeleton (shimmer) loading placeholders.
// Use these instead of a centred spinner while a page loads its data:
//   _loading ? const SkeletonList() : ...real content...
// Presets: SkeletonList, SkeletonCards, SkeletonWideCards, SkeletonProfile,
//          SkeletonForm, SkeletonChat. Build your own from Shimmer + Bone.
import 'package:flutter/material.dart';

import 'theme.dart';

/// Sweeps a soft highlight across everything [Bone]s draw inside [child].
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final base = dark ? const Color(0xFF242A3D) : const Color(0xFFE6E9F1);
    final glow = dark ? const Color(0xFF353D58) : const Color(0xFFF7F8FC);
    // Respect "remove animations": show still placeholders.
    if (MediaQuery.of(context).disableAnimations) {
      return _Palette(base, widget.child);
    }
    return _Palette(
      base,
      AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder:
            (_, child) => ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) {
                final t = _c.value * 2 - 0.5; // -0.5 .. 1.5
                return LinearGradient(
                  colors: [base, glow, base],
                  stops: const [0.35, 0.5, 0.65],
                  begin: Alignment(-1 + 2 * t - 1, -0.3),
                  end: Alignment(-1 + 2 * t + 1, 0.3),
                ).createShader(r);
              },
              child: child,
            ),
      ),
    );
  }
}

class _Palette extends InheritedWidget {
  final Color base;
  const _Palette(this.base, Widget child) : super(child: child);
  static Color of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<_Palette>()?.base ??
      (c.isDark ? const Color(0xFF242A3D) : const Color(0xFFE6E9F1));
  @override
  bool updateShouldNotify(_Palette o) => o.base != base;
}

/// One grey placeholder block (text line, image, button...).
class Bone extends StatelessWidget {
  final double? width, height;
  final double radius;
  final bool circle;
  const Bone({super.key, this.width, this.height = 12, this.radius = 8})
    : circle = false;
  const Bone.circle(double size, {super.key})
    : width = size,
      height = size,
      radius = 0,
      circle = true;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: _Palette.of(context),
      shape: circle ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: circle ? null : BorderRadius.circular(radius),
    ),
  );
}

/// Wraps a preset: shimmering, not clickable, not scrollable by the user.
class _Frame extends StatelessWidget {
  final Widget child;
  const _Frame(this.child);
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: IgnorePointer(child: Shimmer(child: child)),
  );
}

/// Rows with a thumbnail and two text lines (bookings, alerts, chats, addresses).
class SkeletonList extends StatelessWidget {
  final int count;
  final bool thumb;
  final EdgeInsets padding;
  const SkeletonList({
    super.key,
    this.count = 7,
    this.thumb = true,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 16),
  });

  @override
  Widget build(BuildContext context) => _Frame(
    ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 18),
      itemBuilder:
          (_, i) => Row(
            children: [
              if (thumb) ...[
                const Bone(width: 64, height: 64, radius: 14),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Bone(width: 120.0 + (i % 3) * 36, height: 13),
                    const SizedBox(height: 9),
                    const Bone(height: 11),
                    const SizedBox(height: 7),
                    Bone(width: 90.0 + (i % 2) * 40, height: 11),
                  ],
                ),
              ),
            ],
          ),
    ),
  );
}

/// Two-column property cards (home, saved).
class SkeletonCards extends StatelessWidget {
  final int count;
  final EdgeInsets padding;
  final bool shrink; // true when placed inside another scroll view
  const SkeletonCards({
    super.key,
    this.count = 6,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 20),
    this.shrink = false,
  });

  @override
  Widget build(BuildContext context) => _Frame(
    GridView.builder(
      shrinkWrap: shrink,
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: count,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.86,
      ),
      itemBuilder:
          (_, __) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Bone(width: double.infinity, height: null, radius: 16),
              ),
              const SizedBox(height: 10),
              const Bone(width: 100, height: 12),
              const SizedBox(height: 6),
              const Bone(width: 64, height: 10),
              const SizedBox(height: 6),
              const Bone(width: 80, height: 11),
            ],
          ),
    ),
  );
}

/// Full-width property cards (search results, landlord listings).
class SkeletonWideCards extends StatelessWidget {
  final int count;
  final bool shrink;
  final EdgeInsets padding;
  const SkeletonWideCards({
    super.key,
    this.count = 3,
    this.shrink = false,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 20),
  });

  @override
  Widget build(BuildContext context) => _Frame(
    ListView.separated(
      shrinkWrap: shrink,
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 22),
      itemBuilder:
          (_, __) => const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Bone(width: double.infinity, height: 170, radius: 18),
              SizedBox(height: 12),
              Bone(width: 200, height: 14),
              SizedBox(height: 8),
              Bone(width: 130, height: 11),
              SizedBox(height: 8),
              Bone(width: 90, height: 13),
            ],
          ),
    ),
  );
}

/// Avatar + name + menu rows (profile, landlord profile).
class SkeletonProfile extends StatelessWidget {
  const SkeletonProfile({super.key});

  @override
  Widget build(BuildContext context) => _Frame(
    ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      children: [
        const Center(child: Bone.circle(88)),
        const SizedBox(height: 16),
        const Center(child: Bone(width: 150, height: 16)),
        const SizedBox(height: 8),
        const Center(child: Bone(width: 100, height: 11)),
        const SizedBox(height: 28),
        for (var i = 0; i < 5; i++) ...[
          const Row(
            children: [
              Bone(width: 38, height: 38, radius: 12),
              SizedBox(width: 14),
              Expanded(child: Bone(height: 13)),
            ],
          ),
          const SizedBox(height: 22),
        ],
      ],
    ),
  );
}

/// Label + field rows (edit profile, settings forms).
class SkeletonForm extends StatelessWidget {
  final int fields;
  const SkeletonForm({super.key, this.fields = 6});

  @override
  Widget build(BuildContext context) => _Frame(
    ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      children: [
        for (var i = 0; i < fields; i++) ...[
          Bone(width: 70.0 + (i % 3) * 25, height: 11),
          const SizedBox(height: 10),
          const Bone(width: double.infinity, height: 48, radius: 12),
          const SizedBox(height: 22),
        ],
        const Bone(width: double.infinity, height: 48, radius: 14),
      ],
    ),
  );
}

/// Alternating chat bubbles.
class SkeletonChat extends StatelessWidget {
  const SkeletonChat({super.key});

  @override
  Widget build(BuildContext context) => _Frame(
    ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        for (var i = 0; i < 6; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Align(
              alignment: i.isEven ? Alignment.centerLeft : Alignment.centerRight,
              child: Bone(width: 130.0 + (i % 3) * 50, height: 40, radius: 18),
            ),
          ),
      ],
    ),
  );
}

/// Whole-screen placeholder used while the app starts and checks the session.
class SkeletonScreen extends StatelessWidget {
  const SkeletonScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
            child: Shimmer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bone(width: 180, height: 22),
                  SizedBox(height: 10),
                  Bone(width: 120, height: 12),
                  SizedBox(height: 20),
                  Bone(width: double.infinity, height: 48, radius: 14),
                ],
              ),
            ),
          ),
          Expanded(child: SkeletonCards()),
        ],
      ),
    ),
  );
}
