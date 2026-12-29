import 'package:flutter/material.dart';

import '../managers/livraisons_manager.dart';
import '../managers/session_manager.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'connexion.dart';
import 'mot_de_passe.dart';

class CompteScreen extends StatelessWidget {
  const CompteScreen({super.key});

  Future<void> _deconnecter(BuildContext context) async {
    final n = LivraisonsManager.instance.enCours.length;
    if (!await confirmer(context,
        titre: 'Se déconnecter ?',
        texte: n == 0
            ? 'Vous ne serez plus averti des nouvelles livraisons sur ce téléphone.'
            : 'Vous avez encore ${pluriel(n, 'livraison')} en cours. Vous devrez vous reconnecter pour saisir le code du client.',
        action: 'Se déconnecter')) {
      return;
    }
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ConnexionScreen()),
        (_) => false);
    await SessionManager.instance.deconnecter();
  }

  @override
  Widget build(BuildContext context) {
    final s = SessionManager.instance;
    final m = LivraisonsManager.instance;
    return SafeArea(
      bottom: false,
      child: Colonne(
        child: ListView(children: [
          const EnTete('Compte'),
          Padding(
            padding: const EdgeInsets.fromLTRB(Dim.marge, 4, Dim.marge, 28),
            child: Column(children: [
              Carte(
                child: Row(children: [
                  Avatar(s.nom, taille: 56),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(s.nom, style: AppTextes.titre),
                        Text(s.telephone, style: AppTextes.secondaire),
                        ListenableBuilder(
                            listenable: m,
                            builder: (context, _) => m.bilan == null
                                ? const SizedBox.shrink()
                                : Text(
                                    '${pluriel(m.bilan!.livreesTotal, 'livraison')} au total',
                                    style: AppTextes.secondaire)),
                      ])),
                  const SizedBox(width: 8),
                  const Etiquette('Livreur', icone: AppIcone.livraison),
                ]),
              ),
              const SizedBox(height: 16),
              Carte(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const MotDePasseScreen())),
                child: const Row(children: [
                  PastilleIcone(AppIcone.cadenas),
                  SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('Mot de passe', style: AppTextes.sousTitre),
                        Text('Changer votre mot de passe',
                            style: AppTextes.secondaire),
                      ])),
                  Icone(AppIcone.chevronDroite,
                      taille: 18, couleur: AppColors.grisTexte),
                ]),
              ),
              const SizedBox(height: 16),
              const Text(
                  'Pour changer votre nom ou votre numéro, adressez-vous à la boutique.',
                  textAlign: TextAlign.center,
                  style: AppTextes.secondaire),
              const SizedBox(height: 24),
              BoutonSecondaire('Se déconnecter',
                  icone: AppIcone.deconnexion,
                  couleur: AppColors.rougeVif,
                  onPressed: () => _deconnecter(context)),
            ]),
          ),
        ]),
      ),
    );
  }
}
