import '../utils/image_cache.dart';
import 'sanction_selector.dart';
// lib/widgets/point_action_panel.dart
//
// Composant partagé pour les écrans Bonus et Pénalité.
// Gère : sélection enfant, cartes de motifs, montant, aperçu, validation,
// état de chargement, historique récent, animations.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../providers/family_provider.dart';
import '../models/child_model.dart';
import '../utils/checklist_helpers.dart';
import '../utils/motif_helpers.dart';
import '../services/motif_preferences_service.dart';
import '../services/action_photo_service.dart';
import '../services/firestore_service.dart';
import '../services/point_action_submission_service.dart';
import '../services/storage_service.dart';
import 'point_action_feedback.dart';

/// Configuration d'un motif de bonus ou pénalité.
class ActionMotif {
  final String id;
  final String emoji;
  final String label;
  final int defaultPoints;
  final bool isOther;

  const ActionMotif(
    this.id,
    this.emoji,
    this.label,
    this.defaultPoints, {
    this.isOther = false,
  });
}

/// Configuration visuelle et métier du panneau.
class PointActionConfig {
  final String title;
  final String subtitle;
  final String buttonText;
  final String category;
  final bool isBonus;
  final Color primaryColor;
  final Color accentColor;
  final Color backgroundColor;
  final List<ActionMotif> motifs;
  final IconData buttonIcon;
  final String successMessage;

  const PointActionConfig({
    required this.title,
    required this.subtitle,
    required this.buttonText,
    required this.category,
    required this.isBonus,
    required this.primaryColor,
    required this.accentColor,
    required this.backgroundColor,
    required this.motifs,
    required this.buttonIcon,
    required this.successMessage,
  });
}

/// Panneau d'action partagé pour Bonus et Pénalité.
/// Le montant se modifie par boutons et presets. Le motif "Autre" permet
/// un champ texte personnalisé pour décrire l'action précisément.
class PointActionPanel extends StatefulWidget {
  final PointActionConfig config;
  final String? initialChildId;
  final List<ChildModel>? children;
  final Future<int> Function(PointActionDraft draft)? submitAction;

  const PointActionPanel({
    super.key,
    required this.config,
    this.initialChildId,
    this.children,
    this.submitAction,
  });

  @override
  State<PointActionPanel> createState() => _PointActionPanelState();
}

class _PointActionPanelState extends State<PointActionPanel>
    with SingleTickerProviderStateMixin {
  static const _uuid = Uuid();

  String? _selectedChildId;
  ActionMotif? _selectedMotif;
  int _amount = 1;
  bool _deductPoints = false;
  int get _effectiveAmount => widget.config.isBonus || _deductPoints ? _amount : 0;
  bool _processing = false;
  bool _verifying = false;
  late AnimationController _celebrationController;
  late Animation<double> _celebrationAnim;
  late TextEditingController _customTextCtrl;
  late FocusNode _customFocusNode;
  Set<String> _favorites = {};
  Map<String, int> _usage = {};
  List<ActionMotif> _sortedMotifs = [];
  final ActionPhotoService _photoService = ActionPhotoService();
  StorageService? _storageServiceInstance;
  StorageService get _storageService =>
      _storageServiceInstance ??= StorageService();
  final PointActionSubmissionCoordinator _submissionCoordinator =
      PointActionSubmissionCoordinator();
  ActionPhoto? _photo;
  String? _actionId;
  String? _uploadedPhotoPath;
  bool _retryStateUncertain = false;
  bool _serverSubmissionStarted = false;
  late bool _pointServiceAvailable;
  bool _checkingPointService = false;
  late final TextEditingController _amountTextCtrl;
  late final TextEditingController _penaltyLinesCountCtrl;
  late final TextEditingController _penaltyLinesInstructionCtrl;
  bool? _hasPenaltyLines;
  String? _sanctionType;
  String? _sanctionLabel;
  int _sanctionReset = 0;

  @override
  void initState() {
    super.initState();
    _selectedChildId = widget.initialChildId;
    _celebrationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _celebrationAnim = CurvedAnimation(
      parent: _celebrationController,
      curve: Curves.easeOut,
    );
    _customTextCtrl = TextEditingController();
    _customFocusNode = FocusNode();
    _amountTextCtrl = TextEditingController(text: _amount.toString());
    _penaltyLinesCountCtrl = TextEditingController();
    _penaltyLinesInstructionCtrl = TextEditingController();
    _pointServiceAvailable = widget.submitAction != null;
    _sortedMotifs = widget.config.motifs;
    _loadPreferences();
    if (widget.submitAction == null) {
      unawaited(_checkPointService());
    }
  }

  Future<void> _checkPointService({bool force = false}) async {
    if (_checkingPointService) return;
    setState(() => _checkingPointService = true);
    final result = await FirestoreService()
        .checkPointActionServiceAvailability(force: force);
    if (!mounted) return;
    setState(() {
      _pointServiceAvailable = result.serviceAvailable;
      _checkingPointService = false;
    });
  }

  Future<void> _loadPreferences() async {
    try {
      final favs =
          await MotifPreferencesService.loadFavorites(widget.config.isBonus);
      final usage =
          await MotifPreferencesService.loadUsage(widget.config.isBonus);
      if (mounted) {
        setState(() {
          _favorites = favs;
          _usage = usage;
          _sortedMotifs = MotifPreferencesService.sortMotifs(
            motifs: widget.config.motifs,
            getId: (m) => m.id,
            isOther: (m) => m.isOther,
            favorites: favs,
            usage: usage,
          );
        });
      }
    } catch (_) {
      // Garder l'ordre par défaut silencieusement
    }
  }

  @override
  void dispose() {
    final orphanPath = _uploadedPhotoPath;
    if (orphanPath != null &&
        !_retryStateUncertain &&
        !_serverSubmissionStarted) {
      unawaited(_storageService.deleteActionPhoto(orphanPath).catchError(
            (_) {},
          ));
    }
    _celebrationController.dispose();
    _customTextCtrl.dispose();
    _customFocusNode.dispose();
    _amountTextCtrl.dispose();
    _penaltyLinesCountCtrl.dispose();
    _penaltyLinesInstructionCtrl.dispose();
    super.dispose();
  }

  bool get _isValid =>
      _selectedChildId != null &&
      !_processing &&
      _pointServiceAvailable &&
      _isMotifValid &&
      _isAmountValid &&
      _isPenaltyLinesValid;
  bool get _editingLocked => _processing || _retryStateUncertain;

  bool get _isAmountValid {
    if (!widget.config.isBonus && !_deductPoints) return true;
    final value = int.tryParse(_amountTextCtrl.text);
    return value != null && value >= 1 && value <= 999;
  }

  bool get _isPenaltyLinesValid {
    if (widget.config.isBonus) return true;
    if (_hasPenaltyLines == null) return false;
    if (_hasPenaltyLines == false) return _deductPoints;
    if ((_sanctionType != 'lines' && _sanctionType != 'essay'))
      return _penaltyLinesInstructionCtrl.text.trim().isNotEmpty;
    final count = int.tryParse(_penaltyLinesCountCtrl.text.trim());
    return count != null && count > 0 && count <= 10000 && (_sanctionType != 'essay' || _penaltyLinesInstructionCtrl.text.trim().isNotEmpty);
  }

  /// Un motif classique est toujours valide. "Autre" nécessite un texte non vide.
  bool get _isMotifValid {
    return isPointActionReasonValid(
      hasSelectedReason: _selectedMotif != null,
      isOther: _selectedMotif?.isOther ?? false,
      customText: _customTextCtrl.text,
    );
  }

  void _selectMotif(ActionMotif motif) {
    if (_editingLocked) return;
    setState(() {
      _selectedMotif = motif;
      _amount = motif.defaultPoints.clamp(1, 999);
      _syncAmountText();
      // Si on quitte "Autre", vider le texte et retirer le focus
      if (!motif.isOther) {
        _customTextCtrl.clear();
        _customFocusNode.unfocus();
      }
    });
    HapticFeedback.selectionClick();
    // Si on sélectionne "Autre", donner le focus après le build
    if (motif.isOther) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _customFocusNode.requestFocus();
      });
    }
  }

  void _syncAmountText() {
    final value = _amount.toString();
    if (_amountTextCtrl.text == value) return;
    _amountTextCtrl.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _adjustAmount(int delta) {
    if (_editingLocked) return;
    setState(() {
      _amount = (_amount + delta).clamp(1, 999);
      _syncAmountText();
    });
    HapticFeedback.selectionClick();
  }

  void _setAmount(int value) {
    if (_editingLocked) return;
    setState(() {
      _amount = value.clamp(1, 999);
      _syncAmountText();
    });
    HapticFeedback.selectionClick();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_processing || _retryStateUncertain) return;
    try {
      final photo = await _photoService.pickAndPrepare(source);
      if (photo == null || !mounted) return;
      final previousUpload = _uploadedPhotoPath;
      if (previousUpload != null) {
        await _storageService.deleteActionPhoto(previousUpload);
        if (!mounted) return;
      }
      setState(() {
        _photo = photo;
        _actionId ??= _uuid.v4();
        _uploadedPhotoPath = null;
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.message),
        backgroundColor: Colors.redAccent,
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Impossible de préparer cette photo. Réessaie.'),
        backgroundColor: Colors.redAccent,
      ));
    }
  }

  void _removePhoto() {
    if (_processing || _retryStateUncertain) return;
    final uploadedPath = _uploadedPhotoPath;
    if (uploadedPath != null) {
      unawaited(
        _storageService.deleteActionPhoto(uploadedPath).catchError((_) {}),
      );
    }
    setState(() {
      _photo = null;
      _uploadedPhotoPath = null;
      _actionId = null;
    });
  }

  Future<void> _apply() async {
    if (_processing || !_isValid) return;

    final fp = widget.children == null ? context.read<FamilyProvider>() : null;
    final messenger = ScaffoldMessenger.of(context);
    final capturedChildId = _selectedChildId!;
    ChildModel? child;
    final availableChildren = widget.children ?? fp!.children;
    for (final candidate in availableChildren) {
      if (candidate.id == capturedChildId) child = candidate;
    }
    if (child == null) {
      messenger.showSnackBar(const SnackBar(
        content: Text(
          'L’enfant sélectionné n’est plus disponible. Choisissez-le à nouveau.',
        ),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    if (!widget.config.isBonus && _deductPoints && _hasPenaltyLines != true && child.points <= 0) {
      HapticFeedback.heavyImpact();
      messenger.showSnackBar(const SnackBar(
        content: Text('Cet enfant n’a aucun point à retirer'),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    setState(() => _processing = true);
    HapticFeedback.mediumImpact();

    // Toutes les valeurs sont figées avant le premier await.
    final childName = child.name;
    final capturedMotif = _selectedMotif!;
    final capturedAmount = _effectiveAmount;
    final capturedIsBonus = widget.config.isBonus;
    final capturedCategory = widget.config.category;
    final capturedPhoto = _photo;
    final capturedFamilyId = fp?.familyId;
    final actionId = _actionId ??= _uuid.v4();
    final reason = resolvePointActionReason(
      isOther: capturedMotif.isOther,
      selectedLabel: capturedMotif.label,
      customText: _customTextCtrl.text,
    )!;
    final actualAmount = actualPenaltyAmount(
      requested: capturedAmount,
      balance: child.points,
      isBonus: capturedIsBonus,
    );
    final capturedLinesCount = _hasPenaltyLines == true
        ? int.parse(_penaltyLinesCountCtrl.text.trim())
        : null;
    final capturedLinesInstruction = _hasPenaltyLines == true
        ? _penaltyLinesInstructionCtrl.text.trim()
        : null;

    if (actualAmount < 1 && _hasPenaltyLines != true) {
      setState(() => _processing = false);
      messenger.showSnackBar(const SnackBar(
        content: Text('Aucun point ne peut être appliqué.'),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    final result = await _submissionCoordinator.submit(
      draft: PointActionDraft(
        actionId: actionId,
        childId: capturedChildId,
        amount: actualAmount,
        reason: reason,
        category: capturedCategory,
        isBonus: capturedIsBonus,
        hasPhoto: capturedPhoto != null,
        penaltyLinesCount: capturedLinesCount,
        penaltyLinesInstruction: capturedLinesInstruction,
        sanctionType: capturedLinesCount != null ? _sanctionType : null,
        sanctionLabel: capturedLinesCount != null ? _sanctionLabel : null,
        onVerifying: () {
          if (mounted) setState(() => _verifying = true);
        },
      ),
      existingPhotoStoragePath: _uploadedPhotoPath,
      uploadPhoto: () async {
        if (capturedPhoto == null || capturedFamilyId == null) {
          throw StateError('Connexion familiale indisponible.');
        }
        final path = await _storageService.uploadActionPhoto(
          familyId: capturedFamilyId,
          actionId: actionId,
          bytes: capturedPhoto.bytes,
          contentType: capturedPhoto.contentType,
          extension: capturedPhoto.extension,
        );
        if (!mounted) {
          await _storageService.deleteActionPhoto(path).catchError((_) {});
          throw StateError('Le panneau a été fermé avant la validation.');
        }
        _uploadedPhotoPath = path;
        return path;
      },
      deletePhoto: (path) => _storageService.deleteActionPhoto(path),
      recordAction: (photoStoragePath) async {
        _serverSubmissionStarted = true;
        final draft = PointActionDraft(
          actionId: actionId,
          childId: capturedChildId,
          amount: actualAmount,
          reason: reason,
          category: capturedCategory,
          isBonus: capturedIsBonus,
          hasPhoto: capturedPhoto != null,
          penaltyLinesCount: capturedLinesCount,
          penaltyLinesInstruction: capturedLinesInstruction,
          sanctionType: capturedLinesCount != null ? _sanctionType : null,
          sanctionLabel: capturedLinesCount != null ? _sanctionLabel : null,
          onVerifying: () {
            if (mounted) setState(() => _verifying = true);
          },
        );
        if (widget.submitAction != null) {
          return widget.submitAction!(draft);
        }
        final entry = await fp!.addPoints(
          capturedChildId,
          actualAmount,
          reason,
          category: capturedCategory,
          isBonus: capturedIsBonus,
          actionId: actionId,
          photoStoragePath: photoStoragePath,
          penaltyLinesCount: capturedLinesCount,
          penaltyLinesInstruction: capturedLinesInstruction,
          sanctionType: capturedLinesCount != null ? _sanctionType : null,
          sanctionLabel: capturedLinesCount != null ? _sanctionLabel : null,
          onVerifying: draft.onVerifying,
        );
        return entry.points;
      },
    );

    _serverSubmissionStarted = false;
    if (!mounted) return;
    if (result.duplicateIgnored) {
      setState(() => _processing = false);
      return;
    }

    if (!result.success) {
      setState(() {
        _processing = false;
        _verifying = false;
        _retryStateUncertain = result.retryStateUncertain;
        _uploadedPhotoPath = result.photoStoragePath;
      });
      showPointActionFailure(
        messenger: messenger,
        message: result.errorMessage!,
      );
      return;
    }

    final appliedAmount = result.appliedAmount!;
    setState(() {
      _selectedMotif = null;
      _customTextCtrl.clear();
      _customFocusNode.unfocus();
      _photo = null;
      _actionId = null;
      _uploadedPhotoPath = null;
      _retryStateUncertain = false;
      _processing = false;
      _verifying = false;
      _hasPenaltyLines = null;
      _deductPoints = false;
      _sanctionReset++;
      _sanctionType = null;
      _sanctionLabel = null;
      _penaltyLinesCountCtrl.clear();
      _penaltyLinesInstructionCtrl.clear();
    });

    if (!MediaQuery.of(context).disableAnimations) {
      unawaited(_celebrationController.forward().then((_) {
        if (mounted) _celebrationController.reset();
      }));
    }
    HapticFeedback.heavyImpact();
    showPointActionSuccess(
      messenger: messenger,
      message: widget.config.successMessage
          .replaceAll('{name}', childName)
          .replaceAll('{amount}', '$appliedAmount'),
      color: widget.config.primaryColor,
    );

    if (!capturedMotif.isOther) {
      unawaited(_incrementAndReload(capturedMotif.id));
    }

    await closePointActionPanelAfterSuccess(context);
  }

  /// Tâche d'arrière-plan : incrémenter le compteur et recharger le tri.
  Future<void> _incrementAndReload(String motifId) async {
    try {
      await MotifPreferencesService.incrementUsage(
          widget.config.isBonus, motifId);
      final favs =
          await MotifPreferencesService.loadFavorites(widget.config.isBonus);
      final usage =
          await MotifPreferencesService.loadUsage(widget.config.isBonus);
      if (mounted) {
        setState(() {
          _favorites = favs;
          _usage = usage;
          _sortedMotifs = MotifPreferencesService.sortMotifs(
            motifs: widget.config.motifs,
            getId: (m) => m.id,
            isOther: (m) => m.isOther,
            favorites: favs,
            usage: usage,
          );
        });
      }
    } catch (_) {
      // Ignorer silencieusement
    }
  }

  Widget _buildMotifCard(ActionMotif motif, {double? width}) {
    final config = widget.config;
    final isSel = _selectedMotif?.label == motif.label;
    final isFav = _favorites.contains(motif.id);

    return GestureDetector(
      onTap: _editingLocked ? null : () => _selectMotif(motif),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: width,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSel
              ? config.primaryColor.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSel ? config.primaryColor : Colors.white12,
            width: isSel ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!motif.isOther)
              Align(
                alignment: Alignment.topRight,
                child: GestureDetector(
                  onTap: _editingLocked
                      ? null
                      : () async {
                          HapticFeedback.selectionClick();
                          final newFavs =
                              await MotifPreferencesService.toggleFavorite(
                            widget.config.isBonus,
                            motif.id,
                          );
                          if (mounted) {
                            setState(() {
                              _favorites = newFavs;
                              _sortedMotifs =
                                  MotifPreferencesService.sortMotifs(
                                motifs: widget.config.motifs,
                                getId: (m) => m.id,
                                isOther: (m) => m.isOther,
                                favorites: _favorites,
                                usage: _usage,
                              );
                            });
                          }
                        },
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Icon(
                      isFav ? Icons.star_rounded : Icons.star_border_rounded,
                      color: isFav ? const Color(0xFFFFD54F) : Colors.white24,
                      size: 18,
                    ),
                  ),
                ),
              ),
            Text(motif.emoji, style: const TextStyle(fontSize: 28)),
            const SizedBox(height: 6),
            Text(
              motif.label,
              style: TextStyle(
                color: isSel ? config.accentColor : Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              '${widget.config.isBonus ? "+" : "-"}${motif.defaultPoints} pts',
              style: TextStyle(
                color: config.primaryColor.withValues(alpha: 0.6),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fp = widget.children == null ? context.watch<FamilyProvider>() : null;
    final children = widget.children ?? fp!.children;
    final config = widget.config;

    // Auto-sélection du premier enfant
    if (_selectedChildId != null && !children.any((c) => c.id == _selectedChildId)) {
      return const Center(child: Text('Profil indisponible. Reviens à la liste des enfants.'));
    }
    if (_selectedChildId == null && children.isNotEmpty) {
      _selectedChildId = children.first.id;
    }

    ChildModel? selectedChild;
    for (final child in children) {
      if (child.id == _selectedChildId) selectedChild = child;
    }

    return Stack(
      children: [
        // Contenu principal
        Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('point_action_scroll_view'),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                      if (selectedChild != null &&
                          (MediaQuery.sizeOf(context).height < 720 ||
                           MediaQuery.textScalerOf(context).scale(16) > 19))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(children: [
                            StableAvatar(photoBase64: selectedChild.photoBase64,
                              emoji: selectedChild.avatar, name: selectedChild.name,
                              radius: 24, color: const Color(0xFFC9F2C6)),
                            const SizedBox(width: 10),
                            Expanded(child: Text('${selectedChild.name} · ${selectedChild.points} pts',
                              maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: config.accentColor,
                                fontSize: 16, fontWeight: FontWeight.w800))),
                          ]))
                      else if (selectedChild != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBF2),
                            borderRadius: BorderRadius.circular(26)),
                          child: Column(children: [
                            Text(config.title, style: const TextStyle(
                              color: Color(0xFF093E22), fontSize: 22, fontWeight: FontWeight.w900)),
                            const SizedBox(height: 8),
                            AnimatedSwitcher(duration: const Duration(milliseconds: 220),
                              child: StableAvatar(key: ValueKey(selectedChild.id),
                                photoBase64: selectedChild.photoBase64,
                                emoji: selectedChild.avatar, name: selectedChild.name,
                                radius: 42, color: const Color(0xFFC9F2C6))),
                            Text(selectedChild.name, style: const TextStyle(
                              color: Color(0xFF093E22), fontSize: 21, fontWeight: FontWeight.w800)),
                            Chip(backgroundColor: const Color(0xFFD8F6CE),
                              side: BorderSide.none,
                              label: Text('${selectedChild.points} pts',
                                style: const TextStyle(color: Color(0xFF093E22),
                                  fontWeight: FontWeight.w800))),
                            Text(config.subtitle, textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFF345A43))),
                          ]),
                        )
                      else
                        Text(config.title),

                    // ── Sélection enfant ──
                    if (children.length > 1)
                      SizedBox(
                        height: 60,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: children.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (_, i) {
                            final c = children[i];
                            final isSel = c.id == _selectedChildId;
                            return GestureDetector(
                              onTap: _editingLocked
                                  ? null
                                  : () => setState(() {
                                        _selectedChildId = c.id;
                                        _selectedMotif = null;
                                        _customTextCtrl.clear();
                                        _customFocusNode.unfocus();
                                      }),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? config.primaryColor
                                          .withValues(alpha: 0.15)
                                      : Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: isSel
                                          ? config.primaryColor
                                          : Colors.white12,
                                      width: isSel ? 2 : 1),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                      StableAvatar(photoBase64: c.photoBase64,
                                        emoji: c.avatar, name: c.name, radius: 15,
                                        color: const Color(0xFFC9F2C6)),
                                    const SizedBox(width: 6),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(c.name,
                                            style: TextStyle(
                                                color: isSel
                                                    ? config.accentColor
                                                    : Colors.white70,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600)),
                                        Text('${c.points} pts',
                                            style: TextStyle(
                                                color: config.primaryColor
                                                    .withValues(alpha: 0.7),
                                                fontSize: 11)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                    const SizedBox(height: 20),

                    // ── Cartes de motifs ──
                    Text('Choisis un motif',
                        style: TextStyle(
                            color: config.accentColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 158 +
                          ((MediaQuery.textScalerOf(context).scale(14) - 14) *
                                  10)
                              .clamp(0, 120),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _sortedMotifs
                            .where((motif) => !motif.isOther)
                            .length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, index) {
                          final motifs = _sortedMotifs
                              .where((motif) => !motif.isOther)
                              .toList(growable: false);
                          return _buildMotifCard(motifs[index], width: 150);
                        },
                      ),
                    ),
                    if (_sortedMotifs.any((motif) => motif.isOther)) ...[
                      const SizedBox(height: 10),
                      _buildMotifCard(
                        _sortedMotifs.firstWhere((motif) => motif.isOther),
                        width: double.infinity,
                      ),
                    ],

                    // ── Champ texte pour motif "Autre" ──
                    if (_selectedMotif?.isOther == true) ...[
                      const SizedBox(height: 10),
                      TextField(
                        key: const ValueKey('point_action_custom_reason'),
                        controller: _customTextCtrl,
                        focusNode: _customFocusNode,
                        enabled: !_editingLocked,
                        maxLength: 100,
                        maxLines: 2,
                        textInputAction: TextInputAction.done,
                        style:
                            TextStyle(color: config.accentColor, fontSize: 16),
                        decoration: InputDecoration(
                          hintText: widget.config.isBonus
                              ? 'Décris la bonne action…'
                              : 'Décris le comportement…',
                          hintStyle: const TextStyle(color: Colors.white24),
                          filled: true,
                          fillColor:
                              config.primaryColor.withValues(alpha: 0.08),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                                color:
                                    config.primaryColor.withValues(alpha: 0.3)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                                color: config.primaryColor, width: 2),
                          ),
                          counterStyle: const TextStyle(
                              color: Colors.white24, fontSize: 11),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 24),
                    ] else ...[
                      const SizedBox(height: 24),
                    ],

                    // ── Montant ──
                    if (_selectedMotif != null) ...[
                      if (!config.isBonus)
                        SwitchListTile(
                          title: const Text('Retirer aussi des points'),
                          subtitle: const Text('Aucun retrait par défaut'),
                          value: _deductPoints,
                          onChanged: _editingLocked ? null : (value) => setState(() { _deductPoints = value; _actionId = null; }),
                        ),
                      Text(config.isBonus ? 'Montant' : 'Points à retirer si l’option est activée',
                          style: TextStyle(
                              color: config.accentColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed:
                                _editingLocked ? null : () => _adjustAmount(-1),
                            icon: const Icon(Icons.remove_circle_outline,
                                color: Colors.white54, size: 36),
                          ),
                          const SizedBox(width: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                            decoration: BoxDecoration(
                              color:
                                  config.primaryColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: config.primaryColor
                                      .withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.config.isBonus ? '+' : '-',
                                  style: TextStyle(
                                    color: config.primaryColor,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                SizedBox(
                                  width: 72,
                                  child: TextField(
                                    controller: _amountTextCtrl,
                                    enabled: !_editingLocked,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    maxLength: 3,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    style: TextStyle(
                                      color: config.primaryColor,
                                      fontSize: 32,
                                      fontWeight: FontWeight.w900,
                                    ),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      counterText: '',
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    onChanged: (text) {
                                      final value = int.tryParse(text);
                                      if (value == null ||
                                          value < 1 ||
                                          value > 999) {
                                        setState(() {});
                                        return;
                                      }
                                      setState(() => _amount = value);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          IconButton(
                            onPressed:
                                _editingLocked ? null : () => _adjustAmount(1),
                            icon: const Icon(Icons.add_circle_outline,
                                color: Colors.white54, size: 36),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Presets rapides
                      Wrap(
                        spacing: 8,
                        children: [1, 2, 3, 4, 5].map((v) {
                          return GestureDetector(
                            onTap: _editingLocked ? null : () => _setAmount(v),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                color: _amount == v
                                    ? config.primaryColor.withValues(alpha: 0.2)
                                    : Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: _amount == v
                                        ? config.primaryColor
                                            .withValues(alpha: 0.5)
                                        : Colors.white12),
                              ),
                              child: Text('$v',
                                  style: TextStyle(
                                      color: _amount == v
                                          ? config.accentColor
                                          : Colors.white54,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700)),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 20),

                      if (!widget.config.isBonus) ...[
                        SanctionSelector(
                          key: ValueKey(_sanctionReset),
                          enabled: !_editingLocked,
                          onChanged: (type, label, instruction) => setState(() {
                            _sanctionType = type;
                            if (type == null) _deductPoints = true;
                            _sanctionLabel = label;
                            _hasPenaltyLines = type != null;
                            _penaltyLinesCountCtrl.text =
                                (type == 'lines' || type == 'essay') ? '' : '1';
                            _penaltyLinesInstructionCtrl.text = instruction;
                            _actionId = null;
                          }),
                        ),
                        if (_hasPenaltyLines == true) ...[
                          if ((_sanctionType == 'lines' || _sanctionType == 'essay'))
                            TextField(
                              key: const ValueKey('penalty_lines_count'),
                              controller: _penaltyLinesCountCtrl,
                              enabled: !_editingLocked,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              decoration: InputDecoration(
                                labelText: _sanctionType == 'essay' ? 'Nombre de lignes de rédaction' : 'Nombre de lignes à copier',
                                errorText: null,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          if ((_sanctionType == 'lines' || _sanctionType == 'essay') &&
                              _penaltyLinesCountCtrl.text.isNotEmpty &&
                              !_isPenaltyLinesValid)
                            const Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: Text(
                                'Le nombre doit être un entier strictement positif.',
                                style: TextStyle(color: Colors.redAccent),
                              ),
                            ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _penaltyLinesInstructionCtrl,
                            enabled: !_editingLocked,
                            maxLength: 500,
                            maxLines: 3,
                            onChanged: (_) => setState(() => _actionId = null),
                            decoration: InputDecoration(
                              labelText: (_sanctionType == 'lines' || _sanctionType == 'essay')
                                  ? (_sanctionType == 'essay' ? 'Questions de réflexion à développer' : 'Texte à recopier (facultatif)')
                                  : 'Consigne à effectuer',
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.deepOrange.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: Colors.deepOrangeAccent),
                            ),
                            child: const Text(
                              "L’accès aux écrans sera interdit jusqu’à validation de la sanction par un parent.",
                              style: TextStyle(
                                color: Colors.orangeAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                      ],

                      // ── Photo facultative ──
                      Text('Photo facultative',
                          style: TextStyle(
                              color: config.accentColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      if (_photo == null)
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _editingLocked
                                  ? null
                                  : () => _pickPhoto(ImageSource.camera),
                              icon: const Icon(Icons.photo_camera_rounded),
                              label: const Text('Appareil photo'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _editingLocked
                                  ? null
                                  : () => _pickPhoto(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_rounded),
                              label: const Text('Galerie'),
                            ),
                          ],
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Column(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(
                                  _photo!.bytes,
                                  height: 180,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton.icon(
                                    onPressed: _editingLocked
                                        ? null
                                        : () => _pickPhoto(ImageSource.gallery),
                                    icon: const Icon(Icons.swap_horiz_rounded),
                                    label: const Text('Remplacer'),
                                  ),
                                  TextButton.icon(
                                    onPressed:
                                        _editingLocked ? null : _removePhoto,
                                    icon: const Icon(
                                        Icons.delete_outline_rounded),
                                    label: const Text('Retirer'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 20),

                      // ── Aperçu ──
                      if (selectedChild != null)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color:
                                    config.primaryColor.withValues(alpha: 0.2)),
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              StableAvatar(photoBase64: selectedChild.photoBase64,
                                emoji: selectedChild.avatar, name: selectedChild.name,
                                radius: 16, color: const Color(0xFFC9F2C6)),
                              const SizedBox(width: 10),
                              Text('${selectedChild.name}:',
                                  style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(width: 8),
                              Text('${selectedChild.points}',
                                  style: const TextStyle(
                                      color: Colors.white38, fontSize: 18)),
                              const SizedBox(width: 8),
                              Icon(Icons.arrow_forward_rounded,
                                  color: config.primaryColor
                                      .withValues(alpha: 0.5),
                                  size: 18),
                              const SizedBox(width: 8),
                              Text(
                                  '${pointActionBalancePreview(balance: selectedChild.points, requested: _effectiveAmount, isBonus: widget.config.isBonus)}',
                                  style: TextStyle(
                                      color: config.primaryColor,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),

                      const SizedBox(height: 16),

                      // ── Historique récent (3 dernières) ──
                      if (fp != null)
                        ..._buildRecentHistory(fp, selectedChild?.id ?? ''),

                      if (!_pointServiceAvailable) ...[
                        const SizedBox(height: 16),
                        const Text(
                          PointActionMaintenanceException.message,
                          key: ValueKey('point_action_maintenance_message'),
                          style: TextStyle(color: Colors.orangeAccent),
                          textAlign: TextAlign.center,
                        ),
                        TextButton.icon(
                          onPressed: _checkingPointService
                              ? null
                              : () => _checkPointService(force: true),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Vérifier à nouveau'),
                        ),
                      ],

                      const SizedBox(height: 20),
                    ],
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const ValueKey('point_action_apply_button'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        _isValid ? config.primaryColor : Colors.white24,
                    disabledBackgroundColor: const Color(0xFF45524E),
                    disabledForegroundColor: Colors.white70,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: _isValid ? 6 : 0,
                  ),
                  onPressed: _isValid ? _apply : null,
                  icon: _processing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Icon(config.buttonIcon),
                  label: Text(
                    _processing
                        ? (_verifying
                            ? 'Vérification de l’enregistrement…'
                            : 'Enregistrement…')
                        : _retryStateUncertain
                            ? 'Réessayer sans doublon'
                            : config.buttonText,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),

        // ── Animation de célébration ──
        if (_celebrationController.isAnimating)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _celebrationAnim,
                builder: (_, __) {
                  return Opacity(
                    opacity: (1 - _celebrationAnim.value) * 0.5,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            config.primaryColor.withValues(alpha: 0.3),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  /// Affiche les 3 derniers bonus ou pénalités de l'enfant sélectionné.
  List<Widget> _buildRecentHistory(FamilyProvider fp, String childId) {
    if (childId.isEmpty) return [];
    final config = widget.config;
    final recent = fp.history
        .where((h) =>
            h.childId == childId &&
            h.isBonus == config.isBonus &&
            h.category == config.category &&
            !h.isPurchase &&
            !h.isPointsTransfer)
        .take(3)
        .toList();
    if (recent.isEmpty) return [];

    return [
      Text('Derniers ${config.isBonus ? "bonus" : "pénalités"}',
          style: TextStyle(
              color: config.accentColor.withValues(alpha: 0.7),
              fontSize: 13,
              fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      ...recent.map((h) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Icon(
                    config.isBonus
                        ? Icons.add_circle_rounded
                        : Icons.remove_circle_rounded,
                    color: config.primaryColor.withValues(alpha: 0.7),
                    size: 14),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(h.reason,
                      style:
                          const TextStyle(color: Colors.white54, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                Text('${config.isBonus ? "+" : "-"}${h.points}',
                    style: TextStyle(
                        color: config.primaryColor.withValues(alpha: 0.7),
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          )),
    ];
  }
}
