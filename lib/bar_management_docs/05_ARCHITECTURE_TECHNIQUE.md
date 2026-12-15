# Architecture technique — MVP
> Version 1.1 · Application web installable sur PC + application mobile Android

## 1. Objectif
Le produit conserve deux interfaces distinctes :
- **PC Windows (serveur)** : application web installable (PWA), ouverte depuis une icône du bureau dans une fenêtre dédiée du navigateur.
- **Android (patron)** : application mobile native Flutter, conservée comme prévu, principalement en consultation.

Le PC Windows reste le centre local : il héberge le backend Dart, l’interface web et la base SQLite. Aucun hébergement cloud ni accès Internet n’est requis pour le fonctionnement quotidien.

## 2. Stack retenue
| Couche | Technologie |
|---|---|
| Interface PC | Flutter Web (PWA) ou frontend web Dart compatible à valider par prototype |
| Application mobile | Flutter Android |
| Langage applicatif/backend | Dart |
| Backend HTTP local | Shelf (ou solution Dart équivalente) |
| API | REST/JSON |
| Base de données centrale | SQLite |
| Accès SQL et migrations | Drift |
| Communication | Wi-Fi local / HTTP(S) local selon le contexte sécurisé retenu |
| Distribution PC | Installation PWA depuis Chrome/Edge ou navigateur compatible |
| Distribution mobile | APK Android |

Le choix final de la stratégie Flutter Web/PWA et du service worker doit être validé par un prototype technique avant de figer les dépendances.

## 3. Architecture logique
### PC Windows
- Navigateur moderne exécutant l’interface web installée.
- Service backend Dart local exposant l’API et servant les fichiers web.
- Base SQLite stockée localement sur le PC.
- Service local configuré pour démarrer automatiquement à l’ouverture de session ou au démarrage du PC.
- Logique métier centralisée côté backend.
- Les validations de commandes et mouvements de stock sont transactionnels.

### Android
- Application mobile Flutter distincte de la version web.
- Client HTTP de l’API locale.
- Consultation du tableau de bord, commandes, ventes et stock.
- Gestion de l’état connecté/déconnecté et de la dernière actualisation.
- Aucune connexion directe au fichier SQLite.
- Aucune écriture métier critique dans le MVP.

## 4. Démarrage et communication
1. Le PC Windows démarre le service local Dart.
2. Le service initialise/ouvre SQLite et expose l’API ainsi que l’application web.
3. Le serveur clique sur l’icône PWA installée sur le bureau ; le navigateur ouvre l’application en fenêtre dédiée.
4. Windows active le point d’accès Wi-Fi (configuration système préalable ou assistance à l’activation).
5. Le patron connecte son Android au réseau Wi-Fi du PC.
6. Android configure ou retrouve l’adresse locale du serveur, idéalement via jumelage/QR code.
7. Android appelle l’API REST ; le backend lit SQLite et renvoie les données autorisées.
8. Les opérations sur PC restent possibles même si le téléphone est déconnecté.

## 5. Installation et fonctionnement PWA
- Fournir un manifeste web avec nom, nom court, icônes, couleurs et `display: standalone`.
- Fournir un service worker pour mettre en cache les ressources statiques de l’interface.
- Ne jamais mettre en cache une réponse métier sensible ou présenter une action comme validée si le backend ne l’a pas confirmée.
- L’installation PWA dépend du navigateur et de ses critères de sécurité ; les contextes `localhost` sont considérés comme sécurisés par les navigateurs modernes. Le mode d’accès réseau local et le besoin éventuel de HTTPS/certificat doivent être testés.
- Le raccourci installé doit ouvrir la bonne adresse locale. Si l’adresse/port change, prévoir un mécanisme de récupération ou de reconfiguration.
- Prévoir un message explicite lorsque le service Dart local n’est pas démarré.
- Le navigateur doit être testé en mode fenêtre autonome et après redémarrage Windows.

## 6. Modules logiciels recommandés
- `core` : configuration, erreurs, horodatage, journalisation.
- `domain` : entités et règles métier.
- `data` : repositories, Drift, migrations.
- `server` : routes HTTP, service local, validation, authentification.
- `features/groups` : gestion du cycle de vie des groupes.
- `features/orders` : commandes et corrections.
- `features/products` : catalogue.
- `features/inventory` : stock et mouvements.
- `features/reports` : agrégations et statistiques.
- `web_app` : interface opérationnelle PC.
- `mobile_app` : application Android du patron.

La structure exacte du dépôt sera décidée pendant l’implémentation, sans architecture excessivement complexe pour le MVP.

## 7. Principes de données et transactions
- Une seule base SQLite centrale sur le PC.
- Ne jamais partager le fichier SQLite via le réseau.
- Chaque validation de commande et sa déduction de stock doivent être dans une transaction unique.
- Utiliser des clés primaires stables et des contraintes d’intégrité.
- Conserver le prix unitaire historique dans chaque ligne de commande.
- Historiser les mouvements de stock.
- Utiliser des migrations versionnées.
- Activer les paramètres SQLite adaptés à la concurrence et à la durabilité (foreign keys et WAL après validation technique).

## 8. API indicative
- `GET /health` : état du service local.
- `GET /dashboard?period=day|week|month`
- `GET /groups?status=active|closed`
- `POST /groups`
- `GET /groups/{id}`
- `POST /groups/{id}/orders`
- `GET /groups/{id}/orders`
- `POST /orders/{id}/cancel`
- `GET /products` et `POST /products`
- `PATCH /products/{id}`
- `GET /inventory`
- `POST /inventory/movements`
- `GET /reports/sales`
- `GET /reports/top-products`

Les contrats précis seront définis avant implémentation. Les routes d’écriture restent réservées à l’interface PC dans le MVP.

## 9. Réseau et sécurité
- API accessible uniquement sur le réseau local, pas exposée sur Internet.
- Authentification ou jeton d’accès pour les appareils autorisés.
- Limiter les endpoints Android à la consultation dans le MVP.
- Configurer le pare-feu Windows pour le port choisi.
- Afficher l’état du service et l’adresse de connexion.
- Ne pas considérer le Wi-Fi local comme une sécurité suffisante.
- Prévoir un jumelage simple Android/PC.
- Valider CORS, origine de l’interface web et protection des requêtes selon l’architecture retenue.

## 10. Point d’accès Windows : risque technique à valider
Flutter/Dart ne fournit pas à lui seul un hotspot Windows. Il faudra valider :
- Compatibilité de la carte Wi-Fi et du pilote avec le point d’accès mobile Windows.
- Activation via les paramètres Windows ou une commande système prise en charge.
- Adresse IP attribuée au PC et plage DHCP.
- Règles du pare-feu.
- Découverte du serveur (adresse affichée/QR code ou découverte locale).
Le fonctionnement du bar ne doit pas dépendre d’Internet.

## 11. Résilience et sauvegarde
- Service backend redémarrable sans perte des données validées.
- Sauvegarde locale quotidienne de SQLite.
- Fonction d’export manuel de sauvegarde.
- Procédure de restauration testée.
- Android affiche une erreur claire si le PC est hors ligne.
- La PWA peut charger son interface en cache, mais les opérations métier exigent le backend disponible.
- Les opérations PC restent disponibles sans Android.

## 12. Tests techniques obligatoires
- Installation PWA et ouverture depuis le bureau.
- Redémarrage Windows et démarrage automatique du service local.
- Accès web local sans Internet.
- Compatibilité navigateur, mode autonome et service worker.
- Transactions commande + stock.
- Double soumission et idempotence.
- Coupure pendant validation.
- Connexion Android au hotspot et appels API.
- Redémarrage PC/backend.
- Sauvegarde/restauration et migration de base.
