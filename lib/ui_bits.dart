import 'package:flutter/material.dart';

import 'motion.dart';
import 'skeleton.dart';
import 'strings.dart';
import 'theme.dart';

/// Keeps content a comfortable width on web / tablets and clear of the notch.
class PageBody extends StatelessWidget {
  final Widget child;
  const PageBody({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: child,
      ),
    ),
  );
}

class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 0, 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: kMuted,
      ),
    ),
  );
}

class MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool danger;
  const MenuTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? Colors.red : context.accent;
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: danger ? Colors.red : null,
        ),
      ),
      subtitle:
          subtitle == null
              ? null
              : Text(
                subtitle!,
                style: const TextStyle(fontSize: 12, color: kMuted),
              ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: danger ? Colors.red : kMuted,
      ),
      onTap: onTap,
    );
  }
}

/// Rounded card that stacks tiles with dividers between them.
class MenuGroup extends StatelessWidget {
  final List<Widget> children;
  const MenuGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) => FadeSlide(
    // Settings and profile lists glide in instead of appearing at once.
    child: Material(
      color: context.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: context.line),
            children[i],
          ],
        ],
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PopIn(child: Icon(icon, size: 56, color: context.line)),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted),
          ),
        ],
      ),
    ),
  );
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorState(this.message, this.onRetry, {super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 52, color: kMuted),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextButton(onPressed: onRetry, child: Text(context.tr('retry'))),
        ],
      ),
    ),
  );
}

/// The small search box used on the list screens.
class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    style: const TextStyle(fontSize: 14),
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search_rounded, size: 20),
      suffixIcon:
          controller.text.isEmpty
              ? null
              : IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
    ),
  );
}

/// Listing photo, or a neutral placeholder when there is none (or it fails to load).
class PropertyThumb extends StatelessWidget {
  final String? url;
  const PropertyThumb(this.url, {super.key});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [context.soft, context.card],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Icon(Icons.apartment_rounded, size: 40, color: context.line),
    );
    final u = url;
    if (u == null || u.isEmpty) return placeholder;
    return Image.network(
      u,
      fit: BoxFit.cover,
      cacheWidth: 500, // decode small: full-size photos freeze the page
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      // Shimmer while the photo downloads, then fade it in.
      loadingBuilder:
          (_, child, p) =>
              p == null
                  ? child
                  : const Shimmer(
                    child: Bone(width: double.infinity, height: null, radius: 0),
                  ),
      frameBuilder:
          (_, child, frame, sync) =>
              sync
                  ? child
                  : AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOut,
                    child: child,
                  ),
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

// ====================================================================
// Interaction helpers: everything clickable should look clickable.
// ====================================================================

/// Wraps anything tappable: pointer cursor + soft lift on hover (mouse) +
/// small squish while pressed (touch and mouse). [onTap] == null = not clickable,
/// so no cursor and no animation.
class Tappable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final double hoverScale;
  final String? tooltip;
  final bool glow; // blurred hover shadow: only for small, few widgets
  const Tappable({
    super.key,
    required this.child,
    required this.onTap,
    this.radius = 12,
    this.hoverScale = 1.02,
    this.tooltip,
    this.glow = false,
  });

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _hover = false, _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    Widget w = AnimatedScale(
      scale: !on ? 1 : (_down ? 0.96 : (_hover ? widget.hoverScale : 1)),
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          boxShadow:
              (on && _hover && widget.glow)
                  ? const [
                    BoxShadow(
                      color: Color(0x331E3FAE),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ]
                  : const [],
        ),
        child: widget.child,
      ),
    );
    w = MouseRegion(
      cursor: on ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit:
          (_) => setState(() {
            _hover = false;
            _down = false;
          }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapUp: on ? (_) => setState(() => _down = false) : null,
        onTapCancel: on ? () => setState(() => _down = false) : null,
        child: w,
      ),
    );
    final tip = widget.tooltip;
    return RepaintBoundary(
      child: tip == null ? w : Tooltip(message: tip, child: w),
    );
  }
}

/// Heart button with a small pop animation when toggled.
class FavButton extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  const FavButton({super.key, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(4),
    child: Tappable(
      onTap: onTap,
      radius: 20,
      hoverScale: 1.18,
      child: CircleAvatar(
        radius: 14,
        backgroundColor: Colors.white,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder:
              (c, a) => ScaleTransition(
                scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
                child: c,
              ),
          child: Icon(
            on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            key: ValueKey(on),
            size: 16,
            color: on ? Colors.red : Colors.black87,
          ),
        ),
      ),
    ),
  );
}

/// The big search box: hover highlights it, focus glows, you can type, open
/// the advanced filters, and press Search (or Enter) to go to the results.
/// [onSearch] == null means "not ready yet" (listings still loading).
class LiveSearchBox extends StatefulWidget {
  final TextEditingController controller;
  final String hint, searchLabel, filterTooltip, clearTooltip;
  final VoidCallback? onSearch;
  final VoidCallback onFilter;
  final int filterCount;
  final bool loading;
  const LiveSearchBox({
    super.key,
    required this.controller,
    required this.hint,
    required this.searchLabel,
    required this.filterTooltip,
    required this.clearTooltip,
    required this.onSearch,
    required this.onFilter,
    this.filterCount = 0,
    this.loading = false,
  });

  @override
  State<LiveSearchBox> createState() => _LiveSearchBoxState();
}

class _LiveSearchBoxState extends State<LiveSearchBox> {
  final _focus = FocusNode();
  bool _hover = false;

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _focus.addListener(_rebuild);
    widget.controller.addListener(_rebuild);
  }

  @override
  void didUpdateWidget(LiveSearchBox old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_rebuild);
      widget.controller.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_rebuild);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    final accent = context.accent;
    final hasText = widget.controller.text.isNotEmpty;
    return MouseRegion(
      cursor: SystemMouseCursors.text,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            width: 1.6,
            color:
                focused
                    ? accent
                    : (_hover ? accent.withAlpha(140) : Colors.transparent),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(
                focused ? 0x401E3FAE : (_hover ? 0x2A1E3FAE : 0x1A1E1B3A),
              ),
              blurRadius: focused ? 24 : 16,
              offset: Offset(0, focused ? 10 : 6),
            ),
          ],
        ),
        child: Row(
          children: [
            AnimatedScale(
              scale: focused ? 1.15 : 1,
              duration: const Duration(milliseconds: 200),
              child: Icon(
                Icons.search_rounded,
                size: 20,
                color: focused ? accent : kMuted,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => widget.onSearch?.call(),
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  isDense: true,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child:
                  hasText
                      ? IconButton(
                        key: const ValueKey('clear'),
                        tooltip: widget.clearTooltip,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          widget.controller.clear();
                          _focus.requestFocus();
                        },
                      )
                      : const SizedBox.shrink(key: ValueKey('noclear')),
            ),
            Badge(
              isLabelVisible: widget.filterCount > 0,
              label: Text('${widget.filterCount}'),
              child: IconButton(
                tooltip: widget.filterTooltip,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.tune_rounded,
                  size: 21,
                  color: widget.filterCount > 0 ? accent : null,
                ),
                onPressed: widget.onFilter,
              ),
            ),
            const SizedBox(width: 2),
            FilledButton(
              onPressed: widget.onSearch,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child:
                    widget.loading
                        ? const SizedBox(
                          key: ValueKey('busy'),
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : Text(
                          widget.searchLabel,
                          key: const ValueKey('label'),
                        ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Which bottom-bar tab is open. Pages pushed on top of the home screen
/// (like the search results) change it and pop back to switch tabs.
final ValueNotifier<int> shellTab = ValueNotifier<int>(0);

/// The customer bottom bar, repeated on pushed pages so it never disappears.
class CustomerNavBar extends StatelessWidget {
  final int selected;
  const CustomerNavBar({super.key, this.selected = 1});

  @override
  Widget build(BuildContext context) => NavigationBar(
    selectedIndex: selected,
    onDestinationSelected: (i) {
      shellTab.value = i;
      Navigator.of(context).popUntil((r) => r.isFirst);
    },
    destinations: [
      NavigationDestination(
        icon: const Icon(Icons.home_rounded),
        label: context.tr('nav_home'),
        tooltip: context.tr('nav_home'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.search_rounded),
        label: context.tr('nav_search'),
        tooltip: context.tr('nav_search'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.notifications_none_rounded),
        label: context.tr('nav_alerts'),
        tooltip: context.tr('nav_alerts'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.person_outline_rounded),
        label: context.tr('nav_profile'),
        tooltip: context.tr('nav_profile'),
      ),
    ],
  );
}


/// Small "Verified" pill: the listing was reviewed and approved by an admin
/// (customers only ever see approved listings). [compact] is for cards.
class VerifiedBadge extends StatelessWidget {
  final bool compact;
  const VerifiedBadge({super.key, this.compact = true});

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 1.5 : 3),
    decoration: BoxDecoration(
      color: const Color(0xFFE3F5E8),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.verified_rounded, size: compact ? 12 : 14, color: const Color(0xFF1E8E3E)),
        const SizedBox(width: 3),
        Text(
          'Verified',
          style: TextStyle(
            fontSize: compact ? 10 : 11.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E8E3E),
          ),
        ),
      ],
    ),
  );
}
