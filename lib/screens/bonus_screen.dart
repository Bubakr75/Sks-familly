import '../widgets/sks_brand_logo.dart';
// lib/screens/bonus_screen.dart
//
// Écran Bonus moderne — utilise PointActionPanel avec configuration bonus.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/emerald_theme.dart';
import '../widgets/point_action_panel.dart';

class BonusScreen extends StatelessWidget {
  const BonusScreen({super.key, this.initialChildId});
  final String? initialChildId;

  static const _config = PointActionConfig(
    title: '✨ Bonus',
    subtitle: 'Récompense une bonne action',
    buttonText: 'Attribuer le bonus',
    category: 'Bonus',
    isBonus: true,
    primaryColor: Color(0xFF10B981),
    accentColor: Color(0xFF6EE7B7),
    backgroundColor: Color(0xFF0F2620),
    buttonIcon: Icons.star_rounded,
    successMessage: '✅ Bonus de {amount} pts attribué à {name} !',
    motifs: [
      ActionMotif('bonus_menage', '🧹', 'Ménage', 1),
      ActionMotif('bonus_devoirs', '📚', 'Devoirs', 1),
      ActionMotif('bonus_entraide', '🤝', 'Entraide', 1),
      ActionMotif('bonus_comportement', '😊', 'Bon comportement', 1),
      ActionMotif('bonus_cuisine', '🍳', 'Aide en cuisine', 1),
      ActionMotif('bonus_chambre', '🛏️', 'Chambre rangée', 1),
      ActionMotif('bonus_effort', '✏️', 'Effort scolaire', 1),
      ActionMotif('bonus_attitude', '🌟', 'Bonne attitude', 1),
      ActionMotif(
        'bonus_autre',
        '✨',
        'Autre bonne action',
        1,
        isOther: true,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EmeraldPalette.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const SksPageTitle('Bonus'),
      ),
      body: PointActionPanel(config: _config, initialChildId: initialChildId),
    );
  }
}
