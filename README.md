# Stark — gestion de bar

Stark est une application Flutter avec un backend Dart/Shelf et une base SQLite. Elle peut être lancée en web avec Docker ou distribuée comme application Windows portable dans un ZIP ; les testeurs n’ont besoin ni de Flutter ni de Chrome.

## Application Windows (ZIP portable ou installateur)

Le projet peut être développé depuis Fedora : la compilation Windows est effectuée par GitHub Actions sur une machine Windows, donc aucun Microsoft Store ni poste Windows de développement n’est requis.

Pour valider le rendu final, lance l’installateur sur Windows 10/11. Bottles exécute le programme via Wine sous Linux et ne reproduit pas complètement les polices, le rendu DPI ni le réseau loopback de Windows ; ce n’est pas une cible de validation prise en charge par Flutter.

1. Envoie tes changements sur GitHub (`git push`).
2. Dans le dépôt GitHub, ouvre **Actions** puis **Windows portable ZIP**.
3. Sélectionne **Run workflow** et lance la compilation.
4. Une fois le workflow terminé, ouvre son résultat et télécharge l’artefact **stark-windows-x64-setup** pour installer l’application, ou **stark-windows-x64** pour la version ZIP portable.
5. Lance `stark-windows-x64-setup.exe` et suis l’assistant ; pour le ZIP, décompresse-le puis lance `stark.exe`.

Le ZIP contient l’exécutable, Flutter et les fichiers nécessaires à l’application. Le backend démarre automatiquement avec Stark ; il n’y a pas de commande Dart à lancer. La base locale est créée dans `%LOCALAPPDATA%\Stark\stark.sqlite` et reste sur l’ordinateur après fermeture de l’application. Le port local `8080` doit être libre.

Tu peux envoyer le ZIP ou l’installateur à ton ami par WhatsApp ou tout autre moyen. Il n’a besoin ni de Flutter, ni de Dart, ni de Chrome. Windows peut afficher un avertissement SmartScreen, car cette version n’est pas signée par un certificat de publication. Pour le ZIP, il faut extraire l’archive avant de lancer l’exécutable.

Pour produire une version nommée, crée et pousse un tag comme `v1.0.0` ; le même workflow se lancera automatiquement. Les artefacts manuels restent disponibles pendant 30 jours dans GitHub Actions.

## Test rapide avec Docker

Pré-requis sur la machine qui héberge Stark :

- Docker installé ;
- le plugin Docker Compose disponible (`docker compose version`) ;
- le port `8080` et le port `8081` accessibles sur le réseau local.

Depuis la racine du projet :

```bash
mkdir -p data
docker compose up --build
```

Lorsque les deux conteneurs sont démarrés, l’application est disponible à l’adresse :

```text
http://localhost:8081
```

Pour des amis connectés au même réseau Wi-Fi, remplacer `localhost` par l’adresse IP de la machine qui héberge Docker :

```text
http://ADRESSE_IP_DE_LA_MACHINE:8081
```

Ils peuvent simplement copier cette adresse dans Firefox, Edge, Safari ou n’importe quel navigateur moderne. Chrome n’est pas requis.

Pour connaître l’adresse IP locale sous Linux :

```bash
hostname -I
```

Pour arrêter l’application :

```bash
docker compose down
```

Les données sont conservées dans `./data/stark.sqlite`. Pour repartir avec une base vide, arrêter les conteneurs puis supprimer uniquement ce fichier :

```bash
docker compose down
rm -f data/stark.sqlite
```

## Lancement sans Docker

Terminal 1 — backend :

```bash
STARK_DB_PATH=stark-dev.sqlite STARK_PORT=8080 dart run bin/server.dart
```

Terminal 2 — frontend Flutter Web :

```bash
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8081
```

Flutter affiche une URL dans le terminal. Copiez-la dans le navigateur de votre choix. Pour un test depuis un autre appareil, utilisez l’adresse IP de la machine à la place de `127.0.0.1`.

## Pourquoi deux ports ?

- `8080` sert l’API Dart et SQLite ;
- `8081` sert l’application web compilée.

Le frontend déduit automatiquement l’adresse du backend à partir de l’adresse utilisée dans le navigateur. Ainsi, si un ami ouvre `http://192.168.1.20:8081`, les appels API utilisent automatiquement `http://192.168.1.20:8080`.

## Dépannage rapide

Vérifier l’API depuis la machine hôte :

```bash
curl http://localhost:8080/health
```

Réponse attendue :

```json
{"status":"ok","service":"stark-bar-backend"}
```

Si l’application reste blanche, regarder les logs :

```bash
docker compose logs -f backend frontend
```

Les erreurs API venant du frontend sont journalisées côté backend avec le préfixe `[CLIENT]`. Les erreurs du glisser-déposer de commandes sont également visibles dans la console DevTools du navigateur avec le préfixe `[ORDERS][DROP]`.

## Développement

Compiler le frontend pour vérifier qu’il est distribuable :

```bash
flutter build web --release --no-wasm-dry-run
```

Analyser le code :

```bash
dart analyze lib
```

# stark
