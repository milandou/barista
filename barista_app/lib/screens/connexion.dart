import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../managers/utilisateur_manager.dart';
import '../services/barista_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'inscription.dart';
import 'navigation_principale.dart';

/// Cadre commun à la connexion et à l'inscription.
class CadreAuth extends StatelessWidget {
  final String titre;
  final String texte;
  final List<Widget> children;
  final bool retour;
  const CadreAuth(
      {super.key,
      required this.titre,
      required this.texte,
      required this.children,
      this.retour = false});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: MediaQuery.sizeOf(context).height * .4,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x8C000000), Color(0x00000000)],
                  stops: [.1, 1]).createShader(r),
              child: Image.asset('assets/images/banner.webp',
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (context, e, s) => const SizedBox.shrink()),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: AutofillGroup(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                              child: Image.asset(
                                  'assets/images/logo_barista.png',
                                  width: 216,
                                  semanticLabel: 'BARISTA')),
                          const SizedBox(height: 44),
                          Semantics(
                              header: true,
                              child: Text(titre, style: AppTextes.ecran)),
                          const SizedBox(height: 6),
                          Text(texte,
                              style: AppTextes.corps
                                  .copyWith(color: const Color(0xFFC4C4C4))),
                          const SizedBox(height: 26),
                          ...children,
                        ]),
                  ),
                ),
              ),
            ),
          ),
          if (retour)
            SafeArea(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: BoutonIcone(AppIcone.retour,
                        label: 'Retour',
                        onPressed: () => Navigator.maybePop(context)))),
        ]),
      );
}

void entrerDansLApplication(BuildContext context) {
  // En démonstration, ne pas proposer d'enregistrer un faux mot de passe.
  TextInput.finishAutofillContext(shouldSave: !AppConfig.demo);
  Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const NavigationPrincipale()),
      (_) => false);
}

class ConnexionScreen extends StatefulWidget {
  const ConnexionScreen({super.key});

  @override
  State<ConnexionScreen> createState() => _ConnexionScreenState();
}

class _ConnexionScreenState extends State<ConnexionScreen> {
  final _form = GlobalKey<FormState>();
  final _telephone = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _envoi = false;

  @override
  void dispose() {
    _telephone.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _seConnecter() async {
    if (_envoi || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    try {
      await UtilisateurManager.instance
          .connecter(_telephone.text.trim(), _motDePasse.text);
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
            titre: 'Connexion',
            texte: 'Retrouvez vos boissons préférées.',
            children: [
              ChampTexte(
                label: 'Téléphone',
                hint: 'Ex : 06 12 34 56 78',
                icone: AppIcone.telephone,
                controller: _telephone,
                clavier: TextInputType.phone,
                formats: [FilteringTextInputFormatter.digitsOnly],
                autofill: const [AutofillHints.telephoneNumber],
                validateur: validerTelephone,
              ),
              ChampTexte(
                label: 'Mot de passe',
                hint: 'Votre mot de passe',
                icone: AppIcone.cadenas,
                controller: _motDePasse,
                motDePasse: true,
                autofill: const [AutofillHints.password],
                action: TextInputAction.done,
                onValide: _seConnecter,
                validateur: (v) =>
                    v.isEmpty ? 'Veuillez saisir votre mot de passe' : null,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  // Aucun service d'envoi de code n'existe encore côté serveur.
                  onPressed: () => afficherMessage(context,
                      'La réinitialisation en ligne n\'est pas encore disponible. Adressez-vous à la boutique.'),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.grisTexte),
                  child: const Text('Mot de passe oublié ?'),
                ),
              ),
              const SizedBox(height: 10),
              BoutonPrincipal('Se connecter',
                  chargement: _envoi, onPressed: _seConnecter),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Flexible(
                    child: Text('Pas encore de compte ?',
                        style: AppTextes.secondaire)),
                TextButton(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const InscriptionScreen())),
                    child: const Text('S\'inscrire')),
              ]),
              const SizedBox(height: 10),
              const BandeauDemo(
                  texte:
                      'Mode démonstration : n\'importe quel numéro et mot de passe conviennent. N\'utilisez pas un vrai mot de passe.'),
            ]),
      );
}
