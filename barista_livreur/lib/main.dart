import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'managers/session_manager.dart';
import 'screens/connexion.dart';
import 'screens/navigation_principale.dart';
import 'services/livreur_api.dart';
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
  await SessionManager.instance.restaurer();
  runApp(const BaristaLivreurApp());
}

final navigateur = GlobalKey<NavigatorState>();
final messagerie = GlobalKey<ScaffoldMessengerState>();

class BaristaLivreurApp extends StatefulWidget {
  const BaristaLivreurApp({super.key});

  @override
  State<BaristaLivreurApp> createState() => _BaristaLivreurAppState();
}

class _BaristaLivreurAppState extends State<BaristaLivreurApp> {
  @override
  void initState() {
    super.initState();
    LivreurApi.instance.surSessionExpiree = () {
      if (!SessionManager.instance.connecte) return;
      SessionManager.instance.oublier();
      navigateur.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const ConnexionScreen()),
          (_) => false);
      messagerie.currentState?.showSnackBar(const SnackBar(
          content: Text('Votre session a expiré. Reconnectez-vous.')));
    };
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'BARISTA Livreur',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigateur,
        scaffoldMessengerKey: messagerie,
        theme: AppTheme.dark,
        home: SessionManager.instance.connecte
            ? const NavigationPrincipale()
            : const ConnexionScreen(),
      );
}
