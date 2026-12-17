import 'package:flutter/material.dart';

import '../models/child_model.dart';
import '../utils/image_cache.dart';

/// Un appareil lié à un enfant ne présente que le profil qui lui correspond.
List<ChildModel> visibleFamilyChildren(
  List<ChildModel> children, {
  required String? memberRole,
  required String? memberChildId,
}) {
  final visible = memberRole == 'child'
      ? children.where((child) => child.id == memberChildId).toList()
      : List<ChildModel>.from(children);
  visible.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return visible;
}

class FamilyProfilesSection extends StatelessWidget {
  const FamilyProfilesSection(
      {super.key,
      required this.children,
      required this.onOpenChild,
      this.onAdjust,
      this.title = 'Ma famille'});

  final List<ChildModel> children;
  final ValueChanged<ChildModel> onOpenChild;
  final String title;

  final void Function(ChildModel child, bool add)? onAdjust;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 16, 10, 4),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFBF2), Color(0xFFF3F8EC)]),
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(children: [
      Text(title, style: const TextStyle(fontSize: 28,
          fontWeight: FontWeight.w900, color: _ink)),
      Container(width: 92, height: 4, margin: const EdgeInsets.only(top: 5, bottom: 16),
        decoration: BoxDecoration(color: const Color(0xFF8ADB76),
          borderRadius: BorderRadius.circular(8))),
      if (children.isEmpty)
        const Padding(padding: EdgeInsets.all(12),
          child: Text('Aucun profil à afficher pour le moment. Les profils se gèrent dans les réglages de la famille.',
            style: TextStyle(color: _ink))),
      for (final child in children)
        Padding(
          key: ValueKey(child.id),
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: Colors.white, elevation: 4, shadowColor: const Color(0x50456337),
            borderRadius: BorderRadius.circular(21), clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onOpenChild(child),
              child: Padding(padding: const EdgeInsets.all(8),
                child: LayoutBuilder(builder: (context, box) {
                  final compact = box.maxWidth < 255 ||
                      MediaQuery.textScalerOf(context).scale(16) > 21;
                  final controls = Row(mainAxisSize: MainAxisSize.min, children: [
                    for (final add in [false, true])
                      _ScoreButton(add: add, name: child.name,
                        onTap: () => onAdjust!(child, add)),
                  ]);
                  return Column(children: [
                    Row(children: [
                      Material(shape: const CircleBorder(), elevation: 3,
                        shadowColor: const Color(0x60477148),
                        child: StableAvatar(photoBase64: child.photoBase64,
                          emoji: child.avatar, name: child.name, radius: 29,
                          color: const Color(0xFFC9F2C6))),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(child.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _ink, fontSize: 19, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 4),
                          DecoratedBox(decoration: BoxDecoration(
                            color: const Color(0xFFD8F6CE), borderRadius: BorderRadius.circular(20)),
                            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              child: FittedBox(fit: BoxFit.scaleDown,
                                child: AnimatedSwitcher(duration: const Duration(milliseconds: 220),
                                  child: Text('★ ${child.points} pts', key: ValueKey(child.points),
                                    style: const TextStyle(color: _ink, fontWeight: FontWeight.w800)))))),
                        ])),
                      if (onAdjust == null) const Icon(Icons.chevron_right, color: _ink)
                      else if (!compact) controls,
                    ]),
                    if (compact && onAdjust != null) controls,
                  ]);
                })),
            ),
          ),
        ),
    ]),
  );
}

const _ink = Color(0xFF093E22);

class _ScoreButton extends StatelessWidget {
  const _ScoreButton({required this.add, required this.name, required this.onTap});
  final bool add;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = add ? const Color(0xFF008730) : const Color(0xFFD93D33);
    return Tooltip(
      message: add ? 'Ajouter des points à $name' : 'Retirer des points à $name',
      child: InkWell(customBorder: const CircleBorder(), onTap: onTap,
        child: SizedBox.square(dimension: 48, child: Center(
          child: Ink(width: 40, height: 40, decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(center: const Alignment(-.35, -.55), radius: .85,
              colors: [add ? const Color(0xFF47CF55) : const Color(0xFFFF917B), color]),
            boxShadow: [BoxShadow(color: color.withValues(alpha: .28),
              offset: const Offset(0, 3), blurRadius: 5)]),
            child: Icon(add ? Icons.add_rounded : Icons.remove_rounded,
                size: 31, color: Colors.white)),
        ))),
    );
  }
}
