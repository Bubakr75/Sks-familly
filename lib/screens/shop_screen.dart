import '../widgets/screen_time_store.dart';
// lib/screens/shop_screen.dart
//
// Boutique de Récompenses SKS Family (remplace l'écran des badges).
// Les enfants y dépensent leurs points durement gagnés pour des privilèges réels.
// Cartes crème et retour tactile animé.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/family_provider.dart';
import '../models/child_model.dart';
import '../models/reward_model.dart';
import '../config/emerald_theme.dart';
import '../utils/image_cache.dart';
import 'wallet_screen.dart';

class ShopScreen extends StatefulWidget {
  final String? childId;
  const ShopScreen({super.key, this.childId});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> with TickerProviderStateMixin {
  late AnimationController _staggerController;
  late Animation<double> _fadeAnim;
  String? _selectedChildId;
  ChildModel? get _selectedChild {
    final fp = context.read<FamilyProvider>();
    if (_selectedChildId != null) {
      return fp.getChild(_selectedChildId!);
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _selectedChildId = widget.childId;
    _staggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnim = CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.1, 0.6, curve: Curves.easeOutCubic),
    );
    _staggerController.forward();
  }

  @override
  void dispose() {
    _staggerController.dispose();
    super.dispose();
  }

  String _formatSaleEnd(DateTime end) {
    final remaining = end.difference(DateTime.now());
    if (remaining.inHours > 0) {
      return 'Encore ${remaining.inHours}h ${remaining.inMinutes % 60}min';
    } else if (remaining.inMinutes > 0) {
      return 'Encore ${remaining.inMinutes}min';
    }
    return 'Se termine bientôt';
  }

  @override
  Widget build(BuildContext context) {
    final fp = context.watch<FamilyProvider>();
    final child =
        _selectedChild ?? (fp.children.isNotEmpty ? fp.children.first : null);

    return Scaffold(
      backgroundColor: const Color(0xFF051410),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ─── HEADER PREMIUM ───
            SliverAppBar(
              expandedHeight: 180,
              backgroundColor: Colors.transparent,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        EmeraldPalette.gold.withValues(alpha: 0.25),
                        EmeraldPalette.emerald.withValues(alpha: 0.1),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Sélecteur enfant
                          if (fp.children.length > 1)
                            Row(
                              children: [
                                _buildChildSelector(fp),
                                const Spacer(),
                                // Solde de points
                                if (child != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 8),
                                    decoration: BoxDecoration(
                                      gradient: EmeraldPalette.goldGradient,
                                      borderRadius: BorderRadius.circular(20),
                                      boxShadow: [
                                        BoxShadow(
                                          color: EmeraldPalette.gold
                                              .withValues(alpha: 0.4),
                                          blurRadius: 16,
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.stars_rounded,
                                            color: Color(0xFF051410), size: 20),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${child.points}',
                                          style: const TextStyle(
                                            color: Color(0xFF051410),
                                            fontSize: 20,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Text('pts',
                                            style: TextStyle(
                                                color: Color(0xFF051410),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600)),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // ─── TITRE BOUTIQUE ───
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: Row(
                    children: [
                      const Text('🛒', style: TextStyle(fontSize: 28)),
                      const SizedBox(width: 10),
                      const Text(
                        'Boutique',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: EmeraldPalette.textPrimary,
                          shadows: [
                            Shadow(color: EmeraldPalette.gold, blurRadius: 20)
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${fp.rewards.length} articles',
                        style: const TextStyle(
                            color: EmeraldPalette.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (child != null)
              SliverToBoxAdapter(
                  child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: ScreenTimeStore(child: child),
              )),
            if (child != null)
              SliverToBoxAdapter(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openWallet(child),
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: EmeraldPalette.gold.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: EmeraldPalette.gold.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.account_balance_wallet_rounded,
                            color: EmeraldPalette.gold),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Cagnotte SKS',
                                style: TextStyle(
                                  color: EmeraldPalette.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${fp.getWalletForChild(child.id).balance} points cagnotte · solde indépendant',
                                style: const TextStyle(
                                  color: EmeraldPalette.gold,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Consulter le solde et l’historique',
                                style: TextStyle(
                                  color: EmeraldPalette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: EmeraldPalette.textSecondary),
                      ],
                    ),
                  ),
                ),
              ),

            // ─── BANNIÈRE SOLDES ───
            if (fp.isSaleActive)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      Colors.redAccent.withValues(alpha: 0.25),
                      Colors.orange.withValues(alpha: 0.15),
                    ]),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: Colors.redAccent.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.local_fire_department_rounded,
                          color: Colors.orange, size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '🔥 ${fp.saleLabel} -${fp.saleDiscountPercent}%',
                              style: const TextStyle(
                                  color: Colors.orange,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900),
                            ),
                            if (fp.saleEndDate != null)
                              Text(
                                _formatSaleEnd(fp.saleEndDate!),
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // ─── GRILLE DE RÉCOMPENSES ───
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: fp.rewards.isEmpty
                  ? const SliverToBoxAdapter(child: _EmptyShop())
                  : SliverGrid(
                      gridDelegate:
                      SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: MediaQuery.sizeOf(context).width < 340 ? 1 : 2,
                        mainAxisSpacing: 14, crossAxisSpacing: 12,
                        mainAxisExtent: 158 + MediaQuery.textScalerOf(context).scale(136),
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final reward = fp.rewards[index];
                          return _RewardCard(
                            reward: reward,
                            child: child,
                            canAfford: child != null &&
                                child.points >= fp.salePrice(reward.cost),
                            onBuy: child == null
                                ? null
                                : () => _showPurchaseDialog(
                                    context, fp, child, reward),
                          );
                        },
                        childCount: fp.rewards.length,
                      ),
                    ),
            ),

            const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
          ],
        ),
      ),
    );
  }

  Widget _buildChildSelector(FamilyProvider fp) {
    return GestureDetector(
      onTap: () => _showChildPicker(fp),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: EmeraldPalette.surface.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: EmeraldPalette.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StableAvatar(photoBase64: _selectedChild?.photoBase64 ?? '',
              emoji: _selectedChild?.avatar ?? '👤', name: _selectedChild?.name ?? '',
              radius: 16, color: EmeraldPalette.surfaceHigh),
            const SizedBox(width: 8),
            Text(
              _selectedChild?.name ?? 'Choisir',
              style: const TextStyle(
                  color: EmeraldPalette.textPrimary,
                  fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more_rounded,
                color: EmeraldPalette.textSecondary, size: 18),
          ],
        ),
      ),
    );
  }

  void _showChildPicker(FamilyProvider fp) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: EmeraldPalette.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                    color: EmeraldPalette.textMuted,
                    borderRadius: BorderRadius.circular(2))),
            const Text('Pour qui ?',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: EmeraldPalette.textPrimary)),
            const SizedBox(height: 14),
            ...fp.children.map((c) => ListTile(
                  leading: StableAvatar(photoBase64: c.photoBase64, emoji: c.avatar,
                    name: c.name, radius: 22, color: EmeraldPalette.surfaceHigh),
                  title: Text(c.name,
                      style:
                          const TextStyle(color: EmeraldPalette.textPrimary)),
                  trailing: Text('${c.points} pts',
                      style: const TextStyle(
                          color: EmeraldPalette.gold,
                          fontWeight: FontWeight.w700)),
                  onTap: () {
                    setState(() => _selectedChildId = c.id);
                    Navigator.pop(ctx);
                  },
                )),
          ],
        ),
      ),
    );
  }

  void _openWallet(ChildModel child) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => WalletScreen(childId: child.id),
        transitionsBuilder: (_, animation, __, child) {
          final offset = Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: offset, child: child),
          );
        },
        transitionDuration: const Duration(milliseconds: 260),
      ),
    );
  }

  void _showPurchaseDialog(BuildContext context, FamilyProvider fp,
      ChildModel child, RewardModel reward) {
    final actualCost = fp.salePrice(reward.cost);
    final isOnSale = fp.isSaleActive && actualCost < reward.cost;
    if (child.points < actualCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '❌ Pas assez de points ! Il te manque ${actualCost - child.points} pts.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: EmeraldPalette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(children: [
          Text(reward.icon, style: const TextStyle(fontSize: 32)),
          const SizedBox(width: 10),
          Expanded(
              child: Text(reward.title,
                  style: const TextStyle(
                      color: EmeraldPalette.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700))),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reward.description,
                style: const TextStyle(color: EmeraldPalette.textSecondary)),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: EmeraldPalette.goldGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.stars_rounded, color: Color(0xFF051410)),
                      const SizedBox(width: 6),
                      // Prix soldé + prix barré si en vente
                      if (isOnSale) ...[
                        Text('$actualCost pts',
                            style: const TextStyle(
                                color: Color(0xFF051410),
                                fontWeight: FontWeight.w800,
                                fontSize: 18)),
                        const SizedBox(width: 6),
                        Text('${reward.cost}',
                            style: TextStyle(
                                color: Color(0xFF051410).withValues(alpha: 0.5),
                                decoration: TextDecoration.lineThrough,
                                fontSize: 14)),
                      ] else
                        Text('$actualCost pts',
                            style: const TextStyle(
                                color: Color(0xFF051410),
                                fontWeight: FontWeight.w800,
                                fontSize: 18)),
                    ],
                  ),
                ),
              ],
            ),
            if (isOnSale) ...[
              const SizedBox(height: 8),
              Center(
                  child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('-${fp.saleDiscountPercent}% 🔥',
                    style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w800)),
              )),
            ],
            const SizedBox(height: 12),
            Center(
                child: Text(
                    'Solde après achat : ${child.points - actualCost} pts',
                    style: const TextStyle(
                        color: EmeraldPalette.textMuted, fontSize: 13))),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _openWallet(child);
            },
            icon: const Icon(Icons.account_balance_wallet_rounded, size: 18),
            label: Text(
              'Cagnotte ${fp.getWalletForChild(child.id).balance}',
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler',
                style: TextStyle(color: EmeraldPalette.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: EmeraldPalette.emerald,
              foregroundColor: const Color(0xFF051410),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              var ok = false;
              try {
                ok = await fp.purchaseReward(child.id, reward.id);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Achat non confirmé. Vérifiez la connexion puis réessayez.'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              }
              if (ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'Points débités — en attente de validation parentale : ${reward.title}.'),
                    backgroundColor: EmeraldPalette.success,
                  ),
                );
              }
            },
            child: const Text('Acheter',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

// ─── Carte de récompense premium ──────────────────────────────
class _RewardCard extends StatefulWidget {
  final RewardModel reward;
  final ChildModel? child;
  final bool canAfford;
  final VoidCallback? onBuy;

  const _RewardCard({
    required this.reward,
    required this.child,
    required this.canAfford,
    this.onBuy,
  });

  @override
  State<_RewardCard> createState() => _RewardCardState();
}

class _RewardCardState extends State<_RewardCard> {
  bool pressed = false;

  @override
  Widget build(BuildContext context) {
    final fp = context.watch<FamilyProvider>();
    final reward = widget.reward;
    final cost = fp.salePrice(reward.cost);
    final sale = fp.isSaleActive && cost < reward.cost;
    final available = widget.canAfford;
    const ink = Color(0xFF093E22);
    final photo = reward.hasPhoto ? ImageCacheUtil.getImage(reward.photoBase64) : null;
    return AnimatedScale(
      scale: pressed ? .96 : 1,
      duration: const Duration(milliseconds: 125),
      child: Material(
        color: const Color(0xFFFFFCF6), elevation: 5,
        borderRadius: BorderRadius.circular(24), clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onBuy,
          onHighlightChanged: (value) => setState(() => pressed = value),
          child: Padding(padding: const EdgeInsets.all(12),
            child: Column(children: [
              Expanded(child: Center(child: DecoratedBox(
                decoration: const BoxDecoration(shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color(0xFFE0F8CB), Color(0x00E0F8CB)])),
                child: photo == null
                    ? FittedBox(child: Text(reward.icon, style: const TextStyle(
                        fontSize: 64, shadows: [Shadow(color: Color(0x35462910),
                          offset: Offset(0, 5), blurRadius: 9)])))
                    : ClipRRect(borderRadius: BorderRadius.circular(18),
                        child: Image(image: photo, fit: BoxFit.contain)),
              ))),
              Text(reward.title, textAlign: TextAlign.center, maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w900)),
              if (reward.description.isNotEmpty)
                Text(reward.description, maxLines: 2, overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF42604D), fontSize: 11)),
              const SizedBox(height: 8),
              FittedBox(fit: BoxFit.scaleDown, child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xFFD8F6CE),
                    borderRadius: BorderRadius.circular(22)),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.stars_rounded, color: Color(0xFFBF7A00), size: 20),
                    Text(' $cost pts', style: const TextStyle(color: ink,
                      fontWeight: FontWeight.w900, fontSize: 15)),
                    if (sale) Text(' ${reward.cost}', style: const TextStyle(
                      color: ink, decoration: TextDecoration.lineThrough)),
                  ])))),
              const SizedBox(height: 10),
              AnimatedContainer(duration: const Duration(milliseconds: 200),
                width: double.infinity, alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    colors: available
                      ? const [Color(0xFF128540), Color(0xFF00612A)]
                      : const [Color(0xFFEDEEEA), Color(0xFFD8DDD6)])),
                child: available
                  ? const FittedBox(child: Text('Choisir', style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800)))
                  : const Icon(Icons.lock_rounded, color: ink, size: 20,
                      semanticLabel: 'Récompense verrouillée')),
            ])),
        ),
      ),
    );
  }
}

class _EmptyShop extends StatelessWidget {
  const _EmptyShop();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Column(
          children: [
            const Text('🛒', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            const Text('Boutique vide',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: EmeraldPalette.textPrimary)),
            const SizedBox(height: 8),
            const Text('Le parent n\'a pas encore ajouté de récompenses.',
                style: TextStyle(color: EmeraldPalette.textMuted)),
          ],
        ),
      ),
    );
  }
}
