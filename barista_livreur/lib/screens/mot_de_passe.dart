import 'package:flutter/material.dart';

import '../services/livreur_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';

class MotDePasseScreen extends StatefulWidget {
  const MotDePasseScreen({super.key});

  @override
  State<MotDePasseScreen> createState() => _MotDePasseScreenState();
}

class _MotDePasseScreenState extends State<MotDePasseScreen> {
  final _form = GlobalKey<FormState>();
  final _actuel = TextEditingController();
  final _nouveau = TextEditingController();
  final _confirmation = TextEditingController();
  bool _envoi = false;

  @override
  void dispose() {
    _actuel.dispose();
    _nouveau.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (_envoi || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    try {
      await LivreurApi.instance.changerMotDePasse(_actuel.text, _nouveau.text);
      if (!mounted) return;
      afficherMessage(context, 'Mot de passe changé',
          icone: AppIcone.coche, couleur: AppColors.succes);
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barreTitre(context, 'Mot de passe'),
        body: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Dim.marge, 12, Dim.marge, 28),
            child: Colonne(
              child: Column(children: [
                ChampTexte(
                    label: 'Mot de passe actuel',
                    hint: 'Votre mot de passe',
                    icone: AppIcone.cadenas,
                    controller: _actuel,
                    motDePasse: true,
                    validateur: (_) =>
                        _actuel.text.isEmpty ? 'À remplir' : null),
                ChampTexte(
                    label: 'Nouveau mot de passe',
                    hint: 'Minimum 8 caractères',
                    icone: AppIcone.cadenas,
                    controller: _nouveau,
                    motDePasse: true,
                    longueurMax: 72,
                    validateur: (_) => _nouveau.text.length < 8
                        ? 'Minimum 8 caractères'
                        : null),
                ChampTexte(
                    label: 'Confirmer le nouveau mot de passe',
                    hint: 'Retapez-le',
                    icone: AppIcone.cadenas,
                    controller: _confirmation,
                    motDePasse: true,
                    longueurMax: 72,
                    action: TextInputAction.done,
                    onValide: _enregistrer,
                    validateur: (_) => _confirmation.text != _nouveau.text
                        ? 'Les mots de passe ne correspondent pas'
                        : null),
                const Text('Vos autres appareils connectés seront déconnectés.',
                    style: AppTextes.secondaire),
              ]),
            ),
          ),
        ),
        bottomNavigationBar: BarreBasse(
            child: BoutonPrincipal('Enregistrer',
                chargement: _envoi, onPressed: _enregistrer)),
      );
}
