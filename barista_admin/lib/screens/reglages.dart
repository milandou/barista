import 'package:flutter/material.dart';

import '../managers/session_manager.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'carrousel.dart';
import 'categories.dart';
import 'connexion.dart';
import 'mot_de_passe.dart';
import 'promotions.dart';

class ReglagesScreen extends StatelessWidget {
  const ReglagesScreen({super.key});

  Future<void> _deconnecter(BuildContext context) async {
    if (!await confirmer(context,
        titre: 'Se déconnecter ?',
        texte: 'Vous ne verrez plus les nouvelles commandes sur ce téléphone.',
        action: 'Se déconnecter')) return;
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ConnexionScreen()),
        (_) => false);
    await SessionManager.instance.deconnecter();
  }

  @override
  Widget build(BuildContext context) {
    final s = SessionManager.instance;
    Widget ligne(AppIcone icone, String titre, String detail, Widget ecran) =>
        InkWell(
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => ecran)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              PastilleIcone(icone),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(titre, style: AppTextes.sousTitre),
                    Text(detail, style: AppTextes.secondaire),
                  ])),
              const Icone(AppIcone.chevronDroite,
                  taille: 18, couleur: AppColors.grisTexte),
            ]),
          ),
        );
    return SafeArea(
      bottom: false,
      child: Colonne(
        child: ListView(children: [
          const EnTete('Réglages'),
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
                      ])),
                  const Etiquette('Admin', icone: AppIcone.bouclier),
                ]),
              ),
              const SizedBox(height: 16),
              Carte(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  ligne(
                      AppIcone.photo,
                      'Carrousel d\'accueil',
                      'Images et textes vus par les clients',
                      const CarrouselScreen()),
                  const Divider(height: 1, indent: 72),
                  ligne(AppIcone.etiquette, 'Happy Hour et livraison',
                      'Horaires, remise et frais', const PromotionsScreen()),
                  const Divider(height: 1, indent: 72),
                  ligne(AppIcone.grille, 'Catégories', 'Rayons du catalogue',
                      const CategoriesScreen()),
                  const Divider(height: 1, indent: 72),
                  ligne(AppIcone.cadenas, 'Mot de passe',
                      'Changer votre mot de passe', const MotDePasseScreen()),
                ]),
              ),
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
