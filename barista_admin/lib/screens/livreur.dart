import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/livreurs_manager.dart';
import '../models/compte.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';

/// Création ou modification d'un compte livreur.
class LivreurScreen extends StatefulWidget {
  final Livreur? livreur;
  const LivreurScreen({super.key, this.livreur});

  @override
  State<LivreurScreen> createState() => _LivreurScreenState();
}

class _LivreurScreenState extends State<LivreurScreen> {
  final _form = GlobalKey<FormState>();
  late final _nom = TextEditingController(text: widget.livreur?.nom);
  late final _telephone =
      TextEditingController(text: widget.livreur?.telephone);
  final _motDePasse = TextEditingController();
  bool _envoi = false;

  @override
  void dispose() {
    _nom.dispose();
    _telephone.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _executer(Future<void> Function() action) async {
    if (_envoi) return;
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    try {
      await action();
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  void _enregistrer() {
    if (!_form.currentState!.validate()) return;
    _executer(() => LivreursManager.instance.enregistrer(widget.livreur?.id,
        _nom.text.trim(), _telephone.text.trim(), _motDePasse.text));
  }

  Future<void> _basculer() async {
    final l = widget.livreur!;
    if (l.actif &&
        !await confirmer(context,
            titre: 'Désactiver ${l.nom} ?',
            texte:
                'Ce livreur sera déconnecté et ne recevra plus de commandes. Vous pourrez le réactiver.',
            action: 'Désactiver')) return;
    if (!mounted) return;
    _executer(() => LivreursManager.instance.activer(l.id, !l.actif));
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.livreur;
    return Scaffold(
      appBar: barreTitre(context, l == null ? 'Nouveau livreur' : l.nom),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Dim.marge, 12, Dim.marge, 28),
          child: Colonne(
            child: Column(children: [
              ChampTexte(
                  label: 'Nom complet',
                  hint: 'Nom du livreur',
                  icone: AppIcone.profil,
                  controller: _nom,
                  longueurMax: 80,
                  majuscules: TextCapitalization.words,
                  validateur: (v) => v.length < 2 ? 'Nom trop court' : null),
              ChampTexte(
                  label: 'Téléphone',
                  hint: 'Ex : 06 12 34 56 78',
                  icone: AppIcone.telephone,
                  controller: _telephone,
                  clavier: TextInputType.phone,
                  formats: [FilteringTextInputFormatter.digitsOnly],
                  validateur: (v) =>
                      v.length < 8 || v.length > 15 ? 'Numéro invalide' : null),
              ChampTexte(
                  label: l == null
                      ? 'Mot de passe'
                      : 'Nouveau mot de passe (facultatif)',
                  hint: l == null
                      ? 'Minimum 8 caractères'
                      : 'Laisser vide pour ne pas le changer',
                  icone: AppIcone.cadenas,
                  controller: _motDePasse,
                  motDePasse: true,
                  longueurMax: 72,
                  action: TextInputAction.done,
                  onValide: _enregistrer,
                  validateur: (_) {
                    final n = _motDePasse.text.length;
                    return n < 8 && (l == null || n > 0)
                        ? 'Minimum 8 caractères'
                        : null;
                  }),
              Text(
                  l == null
                      ? 'Le livreur se connectera avec ce numéro et ce mot de passe dans l\'application livreurs.'
                      : 'Changer le mot de passe déconnecte le livreur de ses appareils.',
                  style: AppTextes.secondaire),
              if (l != null) ...[
                const SizedBox(height: 28),
                BoutonSecondaire(
                    l.actif ? 'Désactiver ce livreur' : 'Réactiver ce livreur',
                    couleur: l.actif ? AppColors.rougeVif : AppColors.succes,
                    onPressed: _envoi ? null : _basculer),
              ],
            ]),
          ),
        ),
      ),
      bottomNavigationBar: BarreBasse(
          child: BoutonPrincipal(l == null ? 'Créer le compte' : 'Enregistrer',
              chargement: _envoi, onPressed: _enregistrer)),
    );
  }
}
