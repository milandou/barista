import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import 'managers/preferences_manager.dart';
import 'managers/utilisateur_manager.dart';
import 'screens/connexion.dart';
import 'screens/navigation_principale.dart';
import 'services/barista_api.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF0C0C0C),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await Future.wait([
    PreferencesManager.instance.charger(),
    UtilisateurManager.instance.restaurer()
  ]);
  runApp(const BaristaApp());
}

final navigateur = GlobalKey<NavigatorState>();
final messagerie = GlobalKey<ScaffoldMessengerState>();

class BaristaApp extends StatefulWidget {
  const BaristaApp({super.key});

  @override
  State<BaristaApp> createState() => _BaristaAppState();
}

class _BaristaAppState extends State<BaristaApp> {
  @override
  void initState() {
    super.initState();
    BaristaApi.instance.surSessionExpiree = () {
      if (!UtilisateurManager.instance.connecte) return;
      UtilisateurManager.instance.oublier();
      navigateur.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const ConnexionScreen()),
          (_) => false);
      messagerie.currentState?.showSnackBar(const SnackBar(
          content: Text('Votre session a expiré. Reconnectez-vous.')));
    };
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BARISTA',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigateur,
      scaffoldMessengerKey: messagerie,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      home: const SplashVideoScreen(),
    );
  }
}

/// Écran de lancement : vidéo plein écran sur fond noir, puis connexion, ou
/// accueil si une session est ouverte. Un appui permet de passer.
class SplashVideoScreen extends StatefulWidget {
  const SplashVideoScreen({super.key});

  @override
  State<SplashVideoScreen> createState() => _SplashVideoScreenState();
}

class _SplashVideoScreenState extends State<SplashVideoScreen> {
  late final VideoPlayerController _controller;
  Timer? _securite;
  bool _ready = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.asset('assets/videos/animate.mp4');
    _controller.addListener(_onVideoStateChanged);
    _lancer();

    // Filet de sécurité : si la vidéo ne se lance pas ou traîne,
    // on bascule quand même après 6 secondes.
    _securite = Timer(const Duration(seconds: 6), _continuer);
  }

  Future<void> _lancer() async {
    try {
      await _controller.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      await _controller.setVolume(0); // vidéo muette
      await _controller.play();
    } catch (_) {
      // Vidéo illisible sur cet appareil : le logo reste affiché un instant.
      if (!mounted) return;
      _securite?.cancel();
      _securite = Timer(const Duration(milliseconds: 1500), _continuer);
    }
  }

  void _onVideoStateChanged() {
    if (!mounted) return;
    final value = _controller.value;
    if (value.isInitialized &&
        value.position >= value.duration &&
        value.duration > Duration.zero) {
      _continuer();
    }
  }

  void _continuer() {
    if (_navigated || !mounted) return;
    _navigated = true;
    final connecte = UtilisateurManager.instance.connecte;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (context, a, b) =>
            connecte ? const NavigationPrincipale() : const ConnexionScreen(),
        transitionsBuilder: (context, animation, secondaire, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _securite?.cancel();
    _controller.removeListener(_onVideoStateChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF211E1A),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _continuer,
        child: Center(
          child: _ready
              ? AspectRatio(
                  aspectRatio: _controller.value.aspectRatio,
                  child: VideoPlayer(_controller))
              : Image.asset('assets/images/logo_barista.png',
                  width: 220, semanticLabel: 'BARISTA'),
        ),
      ),
    );
  }
}
