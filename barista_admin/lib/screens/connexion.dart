import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/session_manager.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'navigation_principale.dart';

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
      await SessionManager.instance
          .connecter(_telephone.text.trim(), _motDePasse.text);
      if (!mounted) return;
      TextInput.finishAutofillContext();
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const NavigationPrincipale()),
          (_) => false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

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
                  colors: [Color(0x73000000), Color(0x00000000)],
                  stops: [.1, 1]).createShader(r),
              child: Image.asset('assets/images/banner.webp',
                  fit: BoxFit.cover, excludeFromSemantics: true),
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
                    child: Form(
                      key: _form,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                                child: Image.asset(
                                    'assets/images/logo_barista.png',
                                    width: 216,
                                    semanticLabel: 'BARISTA')),
                            const SizedBox(height: 14),
                            const Center(
                                child: Etiquette('Administration',
                                    icone: AppIcone.bouclier)),
                            const SizedBox(height: 40),
                            Semantics(
                                header: true,
                                child: const Text('Connexion',
                                    style: AppTextes.ecran)),
                            const SizedBox(height: 6),
                            Text(
                                'Accès réservé aux responsables de la boutique.',
                                style: AppTextes.corps
                                    .copyWith(color: const Color(0xFFC4C4C4))),
                            const SizedBox(height: 26),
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
                              validateur: (_) => _motDePasse.text.isEmpty
                                  ? 'Veuillez saisir votre mot de passe'
                                  : null,
                            ),
                            const SizedBox(height: 10),
                            BoutonPrincipal('Se connecter',
                                chargement: _envoi, onPressed: _seConnecter),
                          ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      );
}
