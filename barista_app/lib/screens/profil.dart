import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/commandes_manager.dart';
import '../managers/preferences_manager.dart';
import '../managers/utilisateur_manager.dart';
import '../models/compte.dart';
import '../services/barista_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'accueil.dart';
import 'adresses.dart';
import 'commandes.dart';
import 'connexion.dart';
import 'favoris.dart';
import 'navigation_principale.dart';
import 'preferences.dart';

class ProfilScreen extends StatelessWidget {
  const ProfilScreen({super.key});

  Future<void> _deconnecter(BuildContext context) async {
    if (!await confirmer(context,
        titre: 'Se déconnecter ?',
        texte:
            'Votre panier sera vidé. Vos commandes restent liées à votre compte.',
        action: 'Se déconnecter')) return;
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ConnexionScreen()),
        (_) => false);
    await UtilisateurManager.instance.deconnecter();
  }

  void _aPropos(BuildContext context) => showAboutDialog(
        context: context,
        applicationName: 'BARISTA',
        applicationVersion: '1.0.0',
        applicationIcon: Image.asset('assets/images/logo_barista.png',
            width: 90, semanticLabel: 'BARISTA'),
        children: const [
          Text('Vos cafés, boissons glacées et douceurs, livrés chez vous.',
              style: AppTextes.corps)
        ],
      );

  @override
  Widget build(BuildContext context) {
    void ouvrir(Widget e) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => e));
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          UtilisateurManager.instance,
          CommandesManager.instance,
          PreferencesManager.instance
        ]),
        builder: (context, _) {
          final m = UtilisateurManager.instance, u = m.utilisateur;
          final actives = CommandesManager.instance.actives.length;
          return ListView(
              padding: const EdgeInsets.fromLTRB(Dim.marge, 18, Dim.marge, 28),
              children: [
                Semantics(
                    header: true,
                    child: const Text('Profil', style: AppTextes.ecran)),
                const SizedBox(height: 18),
                Carte(
                  padding: const EdgeInsets.all(18),
                  child: Row(children: [
                    Avatar(u.initiales, taille: 62),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(u.nom,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextes.titre),
                            const SizedBox(height: 4),
                            Text(u.telephone, style: AppTextes.secondaire),
                            if (u.email.isNotEmpty)
                              Text(u.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextes.secondaire),
                          ]),
                    ),
                    BoutonIcone(AppIcone.crayon,
                        label: 'Modifier mon profil',
                        fond: AppColors.rougeFond,
                        couleur: AppColors.rougeVif,
                        onPressed: () => ouvrir(const ModifierProfilScreen())),
                  ]),
                ),
                const SizedBox(height: 14),
                const BandeauDemo(),
                _section('Mon activité'),
                _Groupe([
                  _Entree(AppIcone.commande, 'Commandes',
                      detail: '${CommandesManager.instance.commandes.length}',
                      onTap: () => NavigationPrincipale.onglet.value = 2),
                  _Entree(AppIcone.livraison, 'Livraisons',
                      detail: actives == 0 ? null : '$actives en cours',
                      onTap: () => ouvrir(const LivraisonsScreen())),
                  _Entree(AppIcone.coeur, 'Favoris',
                      detail: '${PreferencesManager.instance.favoris.length}',
                      onTap: () => ouvrir(const FavorisScreen())),
                ]),
                _section('Mon compte'),
                _Groupe([
                  _Entree(AppIcone.profil, 'Gérer mon compte',
                      onTap: () => ouvrir(const ModifierProfilScreen())),
                  _Entree(AppIcone.position, 'Mes adresses',
                      detail:
                          m.adressesChargees ? '${m.adresses.length}' : null,
                      onTap: () => ouvrir(const AdressesScreen())),
                  _Entree(AppIcone.reglages, 'Préférences',
                      onTap: () => ouvrir(const PreferencesScreen())),
                  _Entree(AppIcone.info, 'À propos',
                      onTap: () => _aPropos(context)),
                ]),
                const SizedBox(height: 28),
                BoutonSecondaire('Se déconnecter',
                    icone: AppIcone.deconnexion,
                    couleur: AppColors.rougeVif,
                    onPressed: () => _deconnecter(context)),
              ]);
        },
      ),
    );
  }

  Widget _section(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 26, 0, 10),
      child: Text(t, style: AppTextes.sousTitre));
}

class _Groupe extends StatelessWidget {
  final List<Widget> entrees;
  const _Groupe(this.entrees);

  @override
  Widget build(BuildContext context) => Carte(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final (i, e) in entrees.indexed) ...[
            if (i > 0)
              const Divider(height: 1, indent: 66, color: AppColors.bordure),
            e
          ],
        ]),
      );
}

class _Entree extends StatelessWidget {
  final AppIcone icone;
  final String label;
  final String? detail;
  final VoidCallback onTap;
  const _Entree(this.icone, this.label, {required this.onTap, this.detail});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(children: [
            PastilleIcone(icone, taille: 38),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: AppTextes.corps)),
            if (detail != null) Text(detail!, style: AppTextes.secondaire),
            const SizedBox(width: 6),
            const Icone(AppIcone.chevronDroite,
                taille: 18, couleur: AppColors.grisTexte),
          ]),
        ),
      );
}

class ModifierProfilScreen extends StatefulWidget {
  const ModifierProfilScreen({super.key});

  @override
  State<ModifierProfilScreen> createState() => _ModifierProfilScreenState();
}

class _ModifierProfilScreenState extends State<ModifierProfilScreen> {
  final _form = GlobalKey<FormState>();
  final _u = UtilisateurManager.instance.utilisateur;
  late final _nom = TextEditingController(text: _u.nom);
  late final _telephone = TextEditingController(text: _u.telephone);
  late final _email = TextEditingController(text: _u.email);
  bool _envoi = false;

  @override
  void dispose() {
    _nom.dispose();
    _telephone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (_envoi || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    try {
      await UtilisateurManager.instance.modifier(Utilisateur(
          nom: _nom.text.trim(),
          telephone: _telephone.text.trim(),
          email: _email.text.trim()));
      if (!mounted) return;
      afficherMessage(context, 'Profil mis à jour',
          icone: AppIcone.cocheCercle, couleur: AppColors.succes);
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barreTitre(context, 'Gérer mon compte'),
        body: Form(
          key: _form,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(Dim.marge, 16, Dim.marge, 24),
              children: [
                ChampTexte(
                    label: 'Nom complet',
                    hint: 'Votre nom',
                    icone: AppIcone.profil,
                    controller: _nom,
                    longueurMax: 80,
                    majuscules: TextCapitalization.words,
                    autofill: const [AutofillHints.name],
                    validateur: (v) =>
                        v.length < 2 ? 'Veuillez saisir votre nom' : null),
                ChampTexte(
                    label: 'Téléphone',
                    hint: 'Ex : 06 12 34 56 78',
                    icone: AppIcone.telephone,
                    controller: _telephone,
                    clavier: TextInputType.phone,
                    formats: [FilteringTextInputFormatter.digitsOnly],
                    autofill: const [AutofillHints.telephoneNumber],
                    validateur: validerTelephone),
                ChampTexte(
                  label: 'E-mail (facultatif)',
                  hint: 'vous@exemple.com',
                  icone: AppIcone.email,
                  controller: _email,
                  clavier: TextInputType.emailAddress,
                  longueurMax: 120,
                  autofill: const [AutofillHints.email],
                  action: TextInputAction.done,
                  onValide: _enregistrer,
                  validateur: (v) => v.isEmpty ||
                          RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)
                      ? null
                      : 'Adresse e-mail invalide',
                ),
              ]),
        ),
        bottomNavigationBar: BarreBasse(
            child: BoutonPrincipal('Enregistrer',
                chargement: _envoi, onPressed: _enregistrer)),
      );
}

/// Livraisons en cours, avec leur suivi.
class LivraisonsScreen extends StatelessWidget {
  const LivraisonsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: barreTitre(context, 'Livraisons en cours'),
      body: const ListeCommandes(actives: true));
}
