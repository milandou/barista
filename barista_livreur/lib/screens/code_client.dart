import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/livraisons_manager.dart';
import '../models/commande.dart';
import '../services/livreur_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';

/// Saisie du code donné par le client. Le serveur seul le vérifie.
class CodeClientScreen extends StatefulWidget {
  final Commande livraison;
  const CodeClientScreen({super.key, required this.livraison});

  @override
  State<CodeClientScreen> createState() => _CodeClientScreenState();
}

class _CodeClientScreenState extends State<CodeClientScreen> {
  static const _longueur = 6;
  String _code = '';
  String? _erreur;
  bool _envoi = false;
  bool _livree = false;
  DateTime? _bloque;
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    _bloquer(widget.livraison.bloqueJusqua);
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  Duration get _attente {
    final d = _bloque?.difference(DateTime.now()) ?? Duration.zero;
    return d.isNegative ? Duration.zero : d;
  }

  bool get _estBloque => _attente > Duration.zero;

  void _bloquer(DateTime? fin) {
    _minuteur?.cancel();
    _bloque = fin;
    if (!_estBloque) return;
    _minuteur = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!_estBloque) {
        t.cancel();
        _erreur = null;
      }
      setState(() {});
    });
  }

  void _taper(String c) {
    if (_envoi || _estBloque || _code.length >= _longueur) return;
    HapticFeedback.selectionClick();
    setState(() {
      _code += c;
      _erreur = null;
    });
  }

  void _effacer() {
    if (_envoi || _code.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _code = _code.substring(0, _code.length - 1));
  }

  Future<void> _valider() async {
    if (_envoi || _code.length != _longueur) return;
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    final m = LivraisonsManager.instance;
    try {
      await m.valider(widget.livraison, _code);
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() => _livree = true);
    } on ApiException catch (e) {
      if (!mounted) return;
      HapticFeedback.vibrate();
      if (e.code == 'pin_bloque' || e.essaisRestants == 0) {
        final fin = await _finDuBlocage();
        if (!mounted) return;
        setState(() {
          _envoi = false;
          _code = '';
          _erreur = 'Trop de codes erronés.';
          _bloquer(fin);
        });
      } else if (e.code == 'commande_introuvable' ||
          e.code == 'statut_invalide') {
        // Annulée ou confiée à un autre entre-temps.
        afficherErreur(context, e);
        Navigator.of(context).pop();
        m.charger();
      } else {
        setState(() {
          _envoi = false;
          if (e.code == 'pin_incorrect') _code = '';
          _erreur = switch (e.essaisRestants) {
            null => e.message,
            1 => 'Code incorrect. Dernier essai avant blocage.',
            final n => 'Code incorrect. Encore $n essais.',
          };
        });
      }
    }
  }

  /// L'attente exacte vient du serveur ; à défaut, sa durée habituelle.
  Future<DateTime?> _finDuBlocage() async {
    try {
      return (await LivreurApi.instance.livraison(widget.livraison.reference))
          .bloqueJusqua;
    } on ApiException {
      return DateTime.now().add(const Duration(minutes: 15));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_envoi,
        child: _livree
            ? _Succes(widget.livraison)
            : Scaffold(
                appBar: barreTitre(context, 'Code du client'),
                body: SafeArea(
                  top: false,
                  child: Colonne(
                    child: LayoutBuilder(
                      builder: (context, c) => SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                            horizontal: Dim.marge, vertical: 8),
                        child: ConstrainedBox(
                          constraints:
                              BoxConstraints(minHeight: c.maxHeight - 16),
                          child: _saisie(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      );

  Widget _saisie() {
    final c = widget.livraison;
    final s = _attente.inSeconds + (_estBloque ? 1 : 0);
    return Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(children: [
        Carte(
          child: Row(children: [
            const PastilleIcone(AppIcone.billet,
                couleur: AppColors.succes, fond: AppColors.succesFond),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('À encaisser · ${c.libellePaiement}',
                      style: AppTextes.legende),
                  Text(fcfa(c.total), style: AppTextes.titre),
                ])),
          ]),
        ),
        const SizedBox(height: 18),
        Text('Demandez à ${c.client.nom} le code affiché dans son application.',
            textAlign: TextAlign.center, style: AppTextes.corps),
        const SizedBox(height: 18),
        Semantics(
          label: 'Code : ${_code.length} chiffres sur $_longueur',
          value: _code.split('').join(' '),
          excludeSemantics: true,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < _longueur; i++) Flexible(child: _case(i)),
          ]),
        ),
        const SizedBox(height: 12),
        // Hauteur réservée : le clavier ne bouge pas quand un message arrive.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Semantics(
            liveRegion: true,
            child: Text(
                _estBloque
                    ? 'Trop de codes erronés. Réessayez dans ${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}.'
                    : _erreur ?? '',
                textAlign: TextAlign.center,
                style:
                    AppTextes.secondaire.copyWith(color: AppColors.rougeVif)),
          ),
        ),
      ]),
      Column(children: [
        for (final rang in const ['123', '456', '789', ' 0<'])
          Row(children: [
            for (final t in rang.split('')) Expanded(child: _touche(t)),
          ]),
        const SizedBox(height: 12),
        BoutonPrincipal('Confirmer la remise',
            icone: AppIcone.coche,
            chargement: _envoi,
            onPressed:
                _code.length == _longueur && !_estBloque ? _valider : null),
      ]),
    ]);
  }

  Widget _case(int i) {
    final remplie = i < _code.length;
    return Container(
      constraints: const BoxConstraints(maxWidth: 50),
      height: 58,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(Dim.rayonPetit),
          border: Border.all(
              width: i == _code.length && !_estBloque ? 2 : 1,
              color: _erreur != null || i == _code.length && !_estBloque
                  ? AppColors.rougeVif
                  : AppColors.bordure)),
      child: Text(remplie ? _code[i] : '',
          textScaler: TextScaler.noScaling, style: AppTextes.ecran),
    );
  }

  Widget _touche(String t) {
    if (t == ' ') return const SizedBox(height: 60);
    final efface = t == '<';
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Semantics(
        button: true,
        label: efface ? 'Effacer' : t,
        excludeSemantics: true,
        child: Material(
          color: efface ? Colors.transparent : AppColors.surface,
          borderRadius: BorderRadius.circular(Dim.rayon),
          child: InkWell(
            key: ValueKey('touche $t'),
            borderRadius: BorderRadius.circular(Dim.rayon),
            onTap: _estBloque
                ? null
                : efface
                    ? _effacer
                    : () => _taper(t),
            child: SizedBox(
              height: 56,
              child: Center(
                child: efface
                    ? const Icon(Icons.backspace_outlined,
                        color: AppColors.blanc, size: 24)
                    : Text(t,
                        textScaler: TextScaler.noScaling,
                        style: AppTextes.ecran.copyWith(
                            color: _estBloque ? AppColors.grisTexte : null)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Succes extends StatelessWidget {
  final Commande c;
  const _Succes(this.c);

  @override
  Widget build(BuildContext context) {
    final reste = LivraisonsManager.instance.enCours.length;
    return Scaffold(
      body: SafeArea(
        child: Colonne(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(children: [
                const PastilleIcone(AppIcone.cocheCercle,
                    couleur: AppColors.succes,
                    fond: AppColors.succesFond,
                    taille: 96),
                const SizedBox(height: 24),
                Semantics(
                    header: true,
                    liveRegion: true,
                    child: const Text('Livraison terminée',
                        textAlign: TextAlign.center, style: AppTextes.ecran)),
                const SizedBox(height: 10),
                Text(
                    'Le code de ${c.client.nom} est bon.\n${fcfa(c.total)} à recevoir : ${c.libellePaiement}.',
                    textAlign: TextAlign.center,
                    style: AppTextes.corps),
                const SizedBox(height: 32),
                BoutonPrincipal(
                    switch (reste) {
                      0 => 'Terminer',
                      1 => 'Voir la dernière livraison',
                      _ => 'Voir les $reste livraisons restantes',
                    },
                    onPressed: () =>
                        Navigator.of(context).popUntil((r) => r.isFirst)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
