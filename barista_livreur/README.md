# BARISTA Livreur

Application mobile (Android et iOS) des livreurs : commandes confiées par la boutique, itinéraire, appel du client et remise confirmée par son code. Elle utilise l'API PHP du projet `barista_app` (dossier `backend`).

## Lancer

Apache et MySQL démarrés dans XAMPP, téléphone sur le même Wi-Fi que le PC :

```
flutter pub get
flutter run --dart-define=API_URL=http://192.168.1.80/api_barista
```

L'adresse est celle du PC (`ipconfig`) ; si elle change, recompiler. En production, l'API doit être en HTTPS.
Les comptes des livreurs se créent dans BARISTA Admin (Comptes, Livreurs).

## Parcours

1. La boutique confie une commande dans BARISTA Admin : elle apparaît ici et le téléphone sonne.
2. « J'ai récupéré la commande » : le client voit son livreur partir. La boutique peut aussi le faire depuis l'admin.
3. « Saisir le code » : le client donne les 6 chiffres affichés dans son application. Le serveur seul les vérifie.

## Organisation

- `services/livreur_api.dart` : routes `/livreur` et `/livraisons` ; `services/telephone.dart` : appels et cartes.
- `managers/livraisons_manager.dart` : livraisons en cours, actualisées toutes les 10 secondes.
- `screens/`, `widgets/`, `theme/` : même identité que les applications cliente et admin.

## Règles

- Le code PIN n'est jamais transmis à cette application. Cinq erreurs bloquent la saisie 15 minutes.
- Si la réponse du serveur se perd pendant la validation, l'application vérifie l'état réel de la commande avant d'annoncer un échec.
- Une fois la commande terminée, le numéro et l'adresse précise du client ne sont plus transmis.
- Les nouvelles livraisons sonnent tant que l'application est ouverte. Il n'y a pas de notification application fermée.

## Tests

`flutter analyze` et `flutter test` (serveur simulé dans `test/faux_serveur.dart`).
