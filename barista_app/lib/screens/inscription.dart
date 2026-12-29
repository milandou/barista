import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/utilisateur_manager.dart';
import '../services/barista_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'connexion.dart';

class InscriptionScreen extends StatefulWidget {
  const InscriptionScreen({super.key});

  @override
  State<InscriptionScreen> createState() => _InscriptionScreenState();
}

class _InscriptionScreenState extends State<InscriptionScreen> {
  final _form = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _telephone = TextEditingController();
  final _motDePasse = TextEditingController();
  final _confirmation = TextEditingController();
  bool _envoi = false;

  @override
  void dispose() {
    for (final c in [_nom, _telephone, _motDePasse, _confirmation]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _sInscrire() async {
    if (_envoi || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    try {
      await UtilisateurManager.instance
          .inscrire(_nom.text.trim(), _telephone.text.trim(), _motDePasse.text);
      if (mounted) entrerDansLApplication(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: CadreAuth(
            titre: 'Inscription',
            texte:
                'Créez votre compte pour commander et suivre vos livraisons.',
            retour: true,
            children: [
              ChampTexte(
                  label: 'Nom complet',
                  hint: 'Votre nom',
                  icone: AppIcone.profil,
                  controller: _nom,
                  longueurMax: 80,
                  majuscules: TextCapitalization.words,
                  autofill: const [AutofillHints.name],
                  validateur: (v) => v.isEmpty
                      ? 'Veuillez saisir votre nom'
                      : (v.length < 2 ? 'Nom trop court' : null)),
              ChampTexte(
                  label: 'Téléphone',
                  hint: 'Ex : 06 12 34 56 78',
                  icone: AppIcone.telephone,
                  controller: _telephone,
                  clavier: TextInputType.phone,
                  formats: [FilteringTextInputFormatter.digitsOnly],
                  autofill: const [AutofillHints.telephoneNumber],
                  validateur: validerTelephone),
              // Validation sur la saisie exacte : les espaces comptent dans un mot de passe.
              ChampTexte(
                  label: 'Mot de passe',
                  hint: 'Minimum 6 caractères',
                  icone: AppIcone.cadenas,
                  controller: _motDePasse,
                  motDePasse: true,
                  longueurMax: 72,
                  autofill: const [AutofillHints.newPassword],
                  validateur: (_) => _motDePasse.text.length < 6
                      ? 'Minimum 6 caractères'
                      : null),
              ChampTexte(
                label: 'Confirmer le mot de passe',
                hint: 'Retapez votre mot de passe',
                icone: AppIcone.cadenas,
                controller: _confirmation,
                motDePasse: true,
                longueurMax: 72,
                action: TextInputAction.done,
                onValide: _sInscrire,
                validateur: (_) => _confirmation.text != _motDePasse.text
                    ? 'Les mots de passe ne correspondent pas'
                    : null,
              ),
              const SizedBox(height: 4),
              BoutonPrincipal('S\'inscrire',
                  chargement: _envoi, onPressed: _sInscrire),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Flexible(
                    child:
                        Text('Déjà un compte ?', style: AppTextes.secondaire)),
                TextButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: const Text('Se connecter')),
              ]),
            ]),
      );
}
