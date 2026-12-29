import 'package:flutter_test/flutter_test.dart';

import 'package:barista_app/main.dart';
import 'package:barista_app/screens/connexion.dart';

void main() {
  testWidgets('L\'app démarre sur le splash vidéo',
      (WidgetTester tester) async {
    await tester.pumpWidget(const BaristaApp());

    // Au démarrage, on est sur le splash.
    expect(find.byType(SplashVideoScreen), findsOneWidget);

    // Pas encore sur l'écran de connexion.
    expect(find.byType(ConnexionScreen), findsNothing);
  });

  testWidgets('Le splash bascule vers l\'écran de connexion',
      (WidgetTester tester) async {
    await tester.pumpWidget(const BaristaApp());

    // Le splash utilise un filet de sécurité de 6 s (cf. main.dart).
    // On avance le temps simulé au-delà pour déclencher la navigation.
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    // La connexion est maintenant affichée.
    expect(find.byType(ConnexionScreen), findsOneWidget);
    expect(find.text('Connexion'), findsOneWidget);
  });
}
