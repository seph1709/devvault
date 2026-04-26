import 'package:flutter/material.dart';
import 'app_colors.dart';

// ── Staggered entrance ─────────────────────────────────────────────────────────

class BounceIn extends StatefulWidget {
  final Widget child;
  final int index;
  const BounceIn({super.key, required this.child, this.index = 0});
  @override
  State<BounceIn> createState() => _BounceInState();
}

class _BounceInState extends State<BounceIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    _slide = Tween(begin: const Offset(0, 0.18), end: Offset.zero)
        .animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack));
    Future.delayed(Duration(milliseconds: 40 + widget.index * 55), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _fade, child: SlideTransition(position: _slide, child: widget.child));
}

// ── Pulsing empty-state icon ───────────────────────────────────────────────────

class PulseIcon extends StatefulWidget {
  final IconData icon;
  final Color color;
  final double size;
  const PulseIcon({super.key, required this.icon, required this.color, this.size = 48});
  @override
  State<PulseIcon> createState() => _PulseIconState();
}

class _PulseIconState extends State<PulseIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _scale = Tween(begin: 1.0, end: 1.15)
        .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut));
    _c.repeat(reverse: true);
  }

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: Icon(widget.icon, color: widget.color, size: widget.size));
}

// ── Press-to-bounce wrapper (Listener = works with any button/FAB) ─────────────

class PressBounce extends StatefulWidget {
  final Widget child;
  const PressBounce({super.key, required this.child});
  @override
  State<PressBounce> createState() => _PressBounceState();
}

class _PressBounceState extends State<PressBounce> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 120));
    _scale = Tween(begin: 1.0, end: 0.88)
        .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _c.forward(),
    onPointerUp: (_) => _c.reverse(),
    onPointerCancel: (_) => _c.reverse(),
    child: ScaleTransition(scale: _scale, child: widget.child),
  );
}

// ── Bouncy bottom navigation bar ──────────────────────────────────────────────

class BouncyNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  const BouncyNavBar({super.key, required this.selectedIndex, required this.onChanged});

  static const _items = [
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Repos'),
    (Icons.bookmark_border_rounded, Icons.bookmark_rounded, 'Bookmarks'),
    (Icons.edit_note_outlined, Icons.edit_note_rounded, 'Notes'),
    (Icons.code_rounded, Icons.code_rounded, 'Snippets'),
    (Icons.folder_outlined, Icons.folder_rounded, 'Box'),
  ];

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: kBorder)),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 60,
        child: Row(
          children: List.generate(_items.length, (i) => _NavItem(
            icon: _items[i].$1,
            selectedIcon: _items[i].$2,
            label: _items[i].$3,
            selected: selectedIndex == i,
            onTap: () => onChanged(i),
          )),
        ),
      ),
    ),
  );
}

class _NavItem extends StatefulWidget {
  final IconData icon, selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem({required this.icon, required this.selectedIcon, required this.label, required this.selected, required this.onTap});
  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
    _scale = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.72).chain(CurveTween(curve: Curves.easeIn)), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.72, end: 1.0).chain(CurveTween(curve: Curves.elasticOut)), weight: 75),
    ]).animate(_c);
  }

  @override
  void didUpdateWidget(_NavItem old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) _c.forward(from: 0);
  }

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final color = widget.selected ? kAccent : kDim;
    return Expanded(
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ScaleTransition(
              scale: _scale,
              child: Icon(widget.selected ? widget.selectedIcon : widget.icon, color: color, size: 24),
            ),
            const SizedBox(height: 3),
            Text(widget.label, style: TextStyle(fontSize: 10, color: color,
                fontWeight: widget.selected ? FontWeight.w700 : FontWeight.normal)),
          ],
        ),
      ),
    );
  }
}
