import 'screen_time_new_screen.dart';
import '../widgets/sks_brand_logo.dart';
// =============================================================================
// SKS Family - Dashboard Émeraude Premium
// =============================================================================
// Refonte style Apple Fitness + Stripe + palette émeraude
// =============================================================================

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/family_provider.dart';
import '../providers/pin_provider.dart';
import '../models/child_model.dart';
import '../models/trade_model.dart';
import '../models/history_entry.dart';
import '../utils/image_cache.dart';
import '../utils/pin_guard.dart';
import '../utils/family_inbox_visibility.dart';
import '../config/emerald_theme.dart';
import '../widgets/tv_focus_wrapper.dart';
import '../widgets/animated_page_transition.dart';
import 'punishment_lines_screen.dart';
import 'trade_screen.dart';
import 'child_dashboard_screen.dart';
import 'pending_requests_screen.dart';
import 'tribunal_screen.dart';
import 'multi_child_evaluation_screen.dart';
import '../widgets/transfer_points_sheet.dart';
import '../widgets/family_inbox_bell.dart';
import '../widgets/home_actions_panel.dart';
import '../widgets/ai_photo_flow.dart';
import 'bonus_screen.dart';
import 'penalty_screen.dart';
import '../widgets/family_profiles_section.dart';
import 'checklist_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  late AnimationController _staggerController;
  late Animation<double> _headerAnim;
  late Animation<double> _profilesAnim;
  late Animation<double> _actionsAnim;
  late Animation<double> _tradesAnim;

  @override
  void initState() {
    super.initState();
    _staggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _headerAnim = CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.0, 0.25, curve: Curves.easeOutCubic),
    );
    _profilesAnim = CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.30, 0.65, curve: Curves.easeOutCubic),
    );
    _actionsAnim = CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.50, 0.85, curve: Curves.easeOutCubic),
    );
    _tradesAnim = CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.70, 1.0, curve: Curves.easeOutCubic),
    );

    _staggerController.forward();
  }

  @override
  void dispose() {
    _staggerController.dispose();
    super.dispose();
  }

  Widget _buildChildAvatar(ChildModel child, double radius) {
    // 🛡️ StableAvatar : la photo ne clignote plus, elle est stable.
    return StableAvatar(
      photoBase64: child.photoBase64,
      emoji: child.avatar,
      name: child.name,
      radius: radius,
      color: EmeraldPalette.emerald.withValues(alpha: 0.4),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Bonjour';
    if (hour < 18) return 'Bon après-midi';
    return 'Bonsoir';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FamilyProvider>(
      builder: (context, fp, _) {
        final sorted = visibleFamilyChildren(fp.children,
            memberRole: fp.memberRole, memberChildId: fp.memberChildId);
        final activeTrades = fp.memberRole == 'child'
            ? <TradeModel>[]
            : fp.trades.where((t) => t.isActive).toList();

        final canUseInbox = shouldShowFamilyInbox(
          isWeb: kIsWeb,
          memberRole: fp.memberRole,
          androidParentMode: context.watch<PinProvider>().isParentMode,
        );
        return EmeraldBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // Header + bouton demandes (badge cloche)
                    _AnimatedFade(
                      animation: _headerAnim,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                    IconButton(tooltip: 'Menu', icon: const Icon(Icons.menu_rounded,
                        color: EmeraldPalette.textPrimary),
                        onPressed: () => Scaffold.of(context).openDrawer()),
                    Expanded(child: Column(children: [
                      const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SksBrandLogo(size: 34),
                        SizedBox(width: 8),
                        Flexible(child: FittedBox(child: Text('SKS Family',
                          style: TextStyle(color: EmeraldPalette.textPrimary,
                            fontWeight: FontWeight.w900, fontSize: 24)))),
                      ]),
                      Text('${_getGreeting()}, la famille.',
                        style: const TextStyle(color: EmeraldPalette.emeraldLight)),
                    ])),
                          if (canUseInbox) ...[
                            if (kIsWeb) const SizedBox(width: 8),
                            _buildRequestsButton(fp),
                          ],
                        ],
                      ),
                    ),

                    if (canUseInbox)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: EmeraldCard(
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              leading: const Icon(Icons.pending_actions_rounded,
                                  color: EmeraldPalette.warning),
                              title: Text(
                                  fp.pendingRequestsCount == 0
                                      ? 'Aucune demande en attente'
                                      : '${fp.pendingRequestsCount} demande${fp.pendingRequestsCount > 1 ? 's' : ''} à traiter',
                                  style: const TextStyle(
                                      color: EmeraldPalette.textPrimary)),
                              trailing: const Icon(Icons.chevron_right_rounded,
                                  color: EmeraldPalette.gold),
                              onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const PendingRequestsScreen())),
                            )),
                      ),

                    // ── Alerte temps d'écran (overtime) ──
                    ..._buildScreenTimeAlerts(fp, sorted),

                    // Profils : ordre alphabétique, sans classement imposé
                    _AnimatedFade(
                      animation: _profilesAnim,
                      child: FamilyProfilesSection(
                          children: sorted,
                      onAdjust: fp.memberRole != 'child' &&
                              context.watch<PinProvider>().canPerformParentAction()
                          ? (child, add) => PinGuard.guardNavigation(context,
                              add ? BonusScreen(initialChildId: child.id)
                                  : PenaltyScreen(initialChildId: child.id))
                          : null,
                          onOpenChild: (child) => Navigator.push(
                              context,
                              ZoomPageRoute(
                                  page: ChildDashboardScreen(
                                      childId: child.id)))),
                    ),

                    const SizedBox(height: 16),
                    EmeraldCard(
                        child: ListTile(
                      leading: const Icon(Icons.sports_esports_rounded,
                          color: EmeraldPalette.gold),
                      title: const Text('Gagner des points, choisir son temps'),
                      subtitle: const Text(
                          'Bonne action : 1 point · 30 min : 3 points · 1 h : 5 points'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (_) => const ScreenTimeNewScreen())),
                    )),
                    HomeActionsPanel(
                      showParentActions: fp.memberRole != 'child' &&
                          context.watch<PinProvider>().canPerformParentAction(),
                      onBonus: () => PinGuard.guardNavigation(
                          context, const BonusScreen()),
                      onPenalty: () => PinGuard.guardNavigation(
                          context, const PenaltyScreen()),
                      onLines: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (_) => const PunishmentLinesScreen())),
                      onPhoto: () => PinGuard.guardAction(context, () {
                        startAiPhotoFlow(context);
                      }),
                      onTransfer: () => showTransferPointsSheet(context),
                    ),
                    // Quick Actions
                    _AnimatedFade(
                      animation: _actionsAnim,
                      child: ExpansionTile(
                        title: const Text('Autres outils',
                            style:
                                TextStyle(color: EmeraldPalette.textPrimary)),
                        iconColor: EmeraldPalette.textSecondary,
                        collapsedIconColor: EmeraldPalette.textSecondary,
                        children: [_buildQuickActions(fp)],
                      ),
                    ),

                    // Activité récente
                    if (fp.history.isNotEmpty)
                      _AnimatedFade(
                        animation: _tradesAnim,
                        child: _buildRecentActivity(fp),
                      ),

                    // Active Trades
                    if (activeTrades.isNotEmpty)
                      _AnimatedFade(
                        animation: _tradesAnim,
                        child: _buildActiveTrades(fp, activeTrades),
                      ),

                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Bannière d'alerte pour les enfants en overtime temps d'écran ──
  List<Widget> _buildScreenTimeAlerts(
      FamilyProvider fp, List<ChildModel> children) {
    final alerts = <Widget>[];
    for (final child in children) {
      final account = fp.getScreenTimeAccount(child.id);
      if (account.isOvertime) {
        alerts.add(GestureDetector(
          onTap: () => Navigator.push(
            context,
            SlidePageRoute(page: const ScreenTimeNewScreen()),
          ),
          child: Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                Colors.redAccent.withValues(alpha: 0.25),
                Colors.red.withValues(alpha: 0.10),
              ]),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: Colors.redAccent.withValues(alpha: 0.5), width: 1.5),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_rounded,
                    color: Colors.redAccent, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '⏰ ${child.name} dépasse son temps d\'écran !',
                        style: const TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${account.overtimeMinutes} min de retard · -${account.overtimePenalty} pts',
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right,
                    color: Colors.redAccent, size: 20),
              ],
            ),
          ),
        ));
      } else if (account.isRunning) {
        alerts.add(GestureDetector(
          onTap: () => Navigator.push(
            context,
            SlidePageRoute(page: const ScreenTimeNewScreen()),
          ),
          child: Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.teal.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: Colors.teal.withValues(alpha: 0.3), width: 1),
            ),
            child: Row(
              children: [
                const Icon(Icons.tv_rounded,
                    color: Colors.tealAccent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '📺 ${child.name} : ${account.sessionRemaining} min restantes',
                    style: const TextStyle(
                        color: Colors.tealAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.chevron_right,
                    color: Colors.tealAccent, size: 20),
              ],
            ),
          ),
        ));
      }
    }
    return alerts;
  }

  // Bouton demandes (cloche + badge) — visible en mode parent
  Widget _buildRequestsButton(FamilyProvider fp) {
    if (!kIsWeb) return _buildAndroidRequestsButton(fp);
    return FamilyInboxBell(
      unreadCount: fp.unreadRequestsCount,
      onTap: () async {
        try {
          await fp.markFamilyInboxRead();
        } catch (_) {}
        if (!mounted) return;
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => const PendingRequestsScreen()));
      },
    );
  }

  /// Conserve strictement le comportement Android historique.
  Widget _buildAndroidRequestsButton(FamilyProvider fp) {
    final pendingCount = fp.pendingRequestsCount;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      child: GestureDetector(
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const PendingRequestsScreen())),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: EmeraldPalette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: (pendingCount > 0
                        ? EmeraldPalette.warning
                        : EmeraldPalette.glassBorder),
                    width: 1),
                boxShadow: pendingCount > 0
                    ? [
                        BoxShadow(
                            color:
                                EmeraldPalette.warning.withValues(alpha: 0.4),
                            blurRadius: 16)
                      ]
                    : null,
              ),
              child: Icon(
                pendingCount > 0
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                color: pendingCount > 0
                    ? EmeraldPalette.warning
                    : EmeraldPalette.textSecondary,
                size: 24,
              ),
            ),
            if (pendingCount > 0)
              Positioned(
                top: -8,
                right: -10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: EmeraldPalette.warning,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: EmeraldPalette.background, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                          color: EmeraldPalette.warning.withValues(alpha: 0.6),
                          blurRadius: 8)
                    ],
                  ),
                  child: Text(
                    pendingCount > 9 ? '9+' : '$pendingCount',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions(FamilyProvider fp) {
    final actions = [
      _Act('Checklist du jour', Icons.checklist_rounded,
          EmeraldPalette.emeraldLight, () {
        Navigator.push(context,
            MaterialPageRoute<void>(builder: (_) => const ChecklistScreen()));
      }),
      _Act('Lignes de punition', Icons.menu_book_rounded, EmeraldPalette.error,
          () {
        Navigator.push(
            context,
            SlidePageRoute(
                page: const PunishmentLinesScreen(),
                direction: SlideDirection.up));
      }),
      _Act("Lignes d'immunité", Icons.shield_rounded, EmeraldPalette.warning,
          () {
        Navigator.push(
            context,
            SlidePageRoute(
                page: const PunishmentLinesScreen(initialTabIndex: 1),
                direction: SlideDirection.up));
      }),
      _Act('Temps Écran', Icons.tv_rounded, EmeraldPalette.info, () {
        _showChildPickerForNav(fp, (childId) {
          Navigator.push(context,
              ZoomPageRoute(page: ChildDashboardScreen(childId: childId)));
        });
      }),
      _Act('Tribunal', Icons.gavel_rounded, const Color(0xFF8B5CF6), () {
        Navigator.push(context, SlidePageRoute(page: const TribunalScreen()));
      }),
      _Act('Transfert', Icons.swap_horiz_rounded, const Color(0xFF06B6D4), () {
        PinGuard.guardAction(context, () => showTransferPointsSheet(context));
      }),
      _Act('Ventes', Icons.storefront_rounded, EmeraldPalette.emerald, () {
        _showChildPickerForNav(fp, (childId) {
          Navigator.push(
              context, DoorPageRoute(page: TradeScreen(childId: childId)));
        });
      }),
      _Act('Notes Scolaires', Icons.note_alt_rounded, const Color(0xFFEC4899),
          () {
        PinGuard.guardNavigation(context, const MultiChildEvaluationScreen());
      }),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const EmeraldSectionTitle(
          title: 'Actions rapides',
          icon: Icons.bolt_outlined,
        ),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.95,
          children: actions
              .map((a) => EmeraldActionTile(
                    label: a.label,
                    icon: a.icon,
                    accentColor: a.color,
                    onTap: a.onTap,
                  ))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildRecentActivity(FamilyProvider fp) {
    // Prendre les 3 dernières entrées d'historique
    final recent = List<HistoryEntry>.from(fp.history.where((entry) =>
        fp.memberRole != 'child' || entry.childId == fp.memberChildId));
    recent.sort((a, b) => b.date.compareTo(a.date));
    final top3 = recent.take(3).toList();

    if (top3.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EmeraldSectionTitle(
          title: 'Activité récente',
          icon: Icons.history_rounded,
        ),
        EmeraldCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: top3.map((entry) {
              final child = fp.getChild(entry.childId);
              return Column(
                children: [
                  EmeraldActivityRow(
                    childName: child?.name ?? 'Enfant',
                    reason: entry.reason,
                    points: entry.points,
                    isBonus: entry.isBonus,
                    date: entry.date,
                    actionBy: entry.displayActorName,
                    onTap: () {
                      if (child != null) {
                        Navigator.push(
                          context,
                          ZoomPageRoute(
                              page: ChildDashboardScreen(childId: child.id)),
                        );
                      }
                    },
                  ),
                  if (entry != top3.last)
                    Divider(
                      color: EmeraldPalette.glassBorder,
                      height: 1,
                      indent: 14,
                      endIndent: 14,
                    ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildActiveTrades(FamilyProvider fp, List<TradeModel> active) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EmeraldSectionTitle(
          title: 'Ventes en cours',
          icon: Icons.storefront_outlined,
          trailing: '${active.length}',
        ),
        ...active.map((trade) {
          final sellerName = fp.getChild(trade.fromChildId)?.name ?? '?';
          final buyerName = fp.getChild(trade.toChildId)?.name ?? '?';
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TvFocusWrapper(
              onTap: () {
                Navigator.push(
                    context,
                    DoorPageRoute(
                        page: TradeScreen(childId: trade.fromChildId)));
              },
              child: EmeraldCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: EmeraldPalette.emerald,
                        boxShadow: [
                          BoxShadow(
                            color:
                                EmeraldPalette.emerald.withValues(alpha: 0.5),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$sellerName → $buyerName',
                            style: EmeraldTypography.heading.copyWith(
                                fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${trade.immunityLines} lignes · ${trade.serviceDescription}',
                            style: EmeraldTypography.caption
                                .copyWith(fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: EmeraldPalette.emerald.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        trade.statusLabel,
                        style: EmeraldTypography.caption.copyWith(
                          color: EmeraldPalette.emeraldLight,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.chevron_right_rounded,
                        color: EmeraldPalette.textMuted, size: 22),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // ─── Sélecteur enfant (gardé à l'identique, fonctionne avec le nouveau thème) ───
  void _showChildPickerForNav(FamilyProvider fp, Function(String) onSelected) {
    final children = visibleFamilyChildren(fp.children,
        memberRole: fp.memberRole, memberChildId: fp.memberChildId);
    if (children.isEmpty) return;
    if (children.length == 1) {
      onSelected(children.first.id);
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _ChildPickerSheet(
        children: children,
        onSelected: (id) {
          Navigator.pop(ctx);
          onSelected(id);
        },
        buildAvatar: _buildChildAvatar,
      ),
    );
  }
}

// ─── Widget d'animation fade + slide ───
class _AnimatedFade extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;

  const _AnimatedFade({required this.animation, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, c) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - animation.value)),
          child: Opacity(opacity: animation.value, child: c),
        );
      },
      child: child,
    );
  }
}

// ─── Sélecteur enfant en bottom sheet (style émeraude) ───
class _ChildPickerSheet extends StatefulWidget {
  final List<ChildModel> children;
  final Function(String) onSelected;
  final Widget Function(ChildModel, double) buildAvatar;

  const _ChildPickerSheet({
    required this.children,
    required this.onSelected,
    required this.buildAvatar,
  });

  @override
  State<_ChildPickerSheet> createState() => _ChildPickerSheetState();
}

class _ChildPickerSheetState extends State<_ChildPickerSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;
  late Animation<double> _slideAnim;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _slideAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic);
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  List<ChildModel> get _filtered => widget.children
      .where((c) => c.name.toLowerCase().contains(_search.toLowerCase()))
      .toList();

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final maxH = MediaQuery.of(context).size.height * 0.85;

    return AnimatedBuilder(
      animation: _slideAnim,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, 60 * (1 - _slideAnim.value)),
        child: Opacity(opacity: _slideAnim.value, child: child),
      ),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: BoxDecoration(
          color: EmeraldPalette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: EmeraldPalette.glassBorder, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: EmeraldPalette.textMuted,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: EmeraldPalette.emeraldGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.people_alt_rounded,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Choisir un enfant',
                      style: EmeraldTypography.heading.copyWith(fontSize: 18)),
                  Text('${widget.children.length} enfants disponibles',
                      style: EmeraldTypography.caption.copyWith(fontSize: 12)),
                ]),
              ]),
            ),
            const SizedBox(height: 20),
            if (widget.children.length > 4) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Container(
                  decoration: BoxDecoration(
                    color: EmeraldPalette.surfaceLow,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: EmeraldPalette.glassBorder),
                  ),
                  child: TextField(
                    onChanged: (v) => setState(() => _search = v),
                    style: EmeraldTypography.body.copyWith(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Rechercher…',
                      hintStyle: TextStyle(color: EmeraldPalette.textMuted),
                      prefixIcon: Icon(Icons.search,
                          color: EmeraldPalette.textMuted, size: 20),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(children: [
                        const Text('📋', style: TextStyle(fontSize: 36)),
                        const SizedBox(height: 8),
                        Text('Aucun résultat',
                            style: EmeraldTypography.caption
                                .copyWith(fontSize: 14)),
                      ]),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final child = filtered[i];
                        return _ChildTile(
                          child: child,
                          accent: EmeraldPalette.emerald,
                          buildAvatar: widget.buildAvatar,
                          onTap: () => widget.onSelected(child.id),
                        );
                      },
                    ),
            ),
            SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
          ],
        ),
      ),
    );
  }
}

class _ChildTile extends StatefulWidget {
  final ChildModel child;
  final Color accent;
  final Widget Function(ChildModel, double) buildAvatar;
  final VoidCallback onTap;

  const _ChildTile({
    required this.child,
    required this.accent,
    required this.buildAvatar,
    required this.onTap,
  });

  @override
  State<_ChildTile> createState() => _ChildTileState();
}

class _ChildTileState extends State<_ChildTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.child;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: _pressed
                ? widget.accent.withValues(alpha: 0.15)
                : EmeraldPalette.surfaceLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _pressed
                  ? widget.accent.withValues(alpha: 0.5)
                  : EmeraldPalette.glassBorder,
              width: 1,
            ),
          ),
          child: Row(children: [
            widget.buildAvatar(c, 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      style: EmeraldTypography.heading
                          .copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: widget.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('Points disponibles',
                          style: TextStyle(
                              color: widget.accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 6),
                    Text('${c.points} pts',
                        style:
                            EmeraldTypography.caption.copyWith(fontSize: 11)),
                  ]),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                color: widget.accent, size: 14),
          ]),
        ),
      ),
    );
  }
}

class _Act {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  _Act(this.label, this.icon, this.color, this.onTap);
}
