# Stark — gestion de bar

Stark est une application web Flutter avec un backend Dart/Shelf et une base SQLite. Le mode recommandé pour faire tester l’application est Docker : les testeurs n’ont besoin ni de Flutter ni de Chrome.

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
