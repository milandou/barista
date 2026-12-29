# BARISTA Admin

Application mobile (Android et iOS) de gestion de la boutique : commandes, produits, promotions, clients et livreurs. Elle utilise l'API PHP du projet `barista_app` (dossier `backend`).

## Lancer

Apache et MySQL démarrés dans XAMPP, téléphone sur le même Wi-Fi que le PC :

```
flutter pub get
flutter run --dart-define=API_URL=http://192.168.1.80/api_barista
```

L'adresse est celle du PC (`ipconfig`) ; si elle change, recompiler. Le compte administrateur se crée avec
`php bin/admin.php "Nom" 06xxxxxxxx` depuis `barista_app/backend`. En production, l'API doit être en HTTPS.

## Organisation

- `services/admin_api.dart` : toutes les routes `/admin`.
- `managers/` : session, commandes en cours (actualisées toutes les 10 secondes), catalogue, livreurs.
- `screens/`, `widgets/`, `theme/` : même identité que l'application cliente.

## Carrousel de l'accueil client

Réglages, puis « Carrousel d'accueil » : image, textes, lien, ordre et visibilité de chaque bannière.
`widgets/carte_banniere.dart` est le même fichier que dans l'application cliente, pour que l'aperçu soit fidèle :
toute modification doit être faite dans les deux projets.

## Règles

- Le code PIN n'apparaît jamais ici ; une commande n'est livrée qu'avec le code donné par le client au livreur.
- Les nouvelles commandes sonnent tant que l'application est ouverte. Il n'y a pas de notification application fermée.

## Tests

`flutter analyze` et `flutter test` (serveur simulé dans `test/faux_serveur.dart`).
