# BARISTA — application cliente

Vente et livraison de cafés, boissons glacées et douceurs (Flutter).

## Lancer

```sh
flutter pub get
flutter run                                            # mode démonstration
flutter run --dart-define=API_URL=https://votre-api    # avec le backend
flutter test
```

Sans `API_URL`, l'application utilise un serveur simulé en mémoire
(`lib/services/api_demo.dart`) : aucune commande n'est transmise, et un bandeau
le signale. **Une version publiée doit toujours être compilée avec `API_URL`.**

## Organisation

- `lib/models` : données échangées avec le serveur
- `lib/services` : contrat `BaristaApi`, versions HTTP et démonstration
- `lib/managers` : état partagé (catalogue, panier, commandes, compte, préférences)
- `lib/widgets` : composants réutilisables, dont `Icone` et `AppIcone` pour les SVG
- `lib/screens` : écrans
- `backend` : API PHP et MySQL, installation dans `backend/README.md`

Le code PIN de remise est généré, vérifié et consommé uniquement par le backend.

`assets/data/catalogue_demo.json` doit rester identique à
`backend/data/catalogue.json` (vérifié par les tests). Ce dernier ne sert qu'à
remplir la base la première fois.
