# Bar Management System — Vision produit
> Version 1.1 · Document de cadrage · Statut : base de référence du MVP

## 1. Résumé
Bar Management System est une application locale de gestion opérationnelle d'un bar. Elle remplace les cahiers utilisés pour suivre les consommations, automatise le calcul des ventes et facilite le suivi du stock. Le serveur utilise une application web installable (PWA) depuis le navigateur d’un PC Windows. Le patron conserve son application mobile Android, qui consulte les données via le réseau Wi-Fi local.

Le produit ne cherche pas à gérer toute l'entreprise : il cible les opérations répétitives qui peuvent être automatisées simplement.

## 2. Problèmes observés
- Les commandes sont notées manuellement après le service.
- Plusieurs commandes successives rendent le suivi d'un même groupe difficile.
- Plusieurs groupes peuvent consommer simultanément, sans nécessairement partager une addition.
- Les calculs de fin de journée prennent du temps et peuvent contenir des erreurs.
- Le stock est difficile à suivre sans inventaire et calculs manuels.
- Le patron manque d'une visibilité synthétique sur l'activité.

## 3. Vision
Permettre au serveur d'enregistrer une commande en quelques gestes, sans ralentir le service, tout en donnant au patron une vue fiable et actualisée des ventes et du stock.

**Principe directeur : l'application doit réduire les frictions, pas déplacer le travail du cahier vers une interface compliquée.**

## 4. Utilisateurs
### Serveur (utilisateur opérationnel)
- Utilise la version web installée sur le bureau du PC Windows. Un clic sur son icône ouvre l’application dans une fenêtre dédiée du navigateur.
- Crée les groupes, saisit et valide les commandes.
- Consulte les consommations en cours.
- Effectue les corrections autorisées et clôture les groupes.

### Patron (utilisateur de consultation)
- Utilise l'application Android.
- Consulte les ventes, les tendances, les groupes actifs et les alertes de stock.
- Ne réalise pas les opérations de caisse ou de paiement dans le MVP.

## 5. Modèle métier central : le groupe
Le système ne gère pas les tables physiques. Toute consommation est rattachée à un **groupe**.
- Un groupe peut représenter une personne seule ou plusieurs personnes.
- Un groupe peut passer plusieurs commandes au fil du temps.
- Chaque groupe possède un historique et un total de consommation propres.
- Plusieurs groupes peuvent être actifs simultanément.
- Un groupe peut être clôturé indépendamment des autres.
- Le nombre de personnes est facultatif et ne doit jamais bloquer la prise de commande.
- Le groupe reçoit un identifiant visible simple (ex. Groupe #014). Le nom est facultatif.

## 6. Objectifs du MVP
1. Remplacer le cahier de commandes.
2. Rendre les commandes successives faciles à rattacher au bon groupe.
3. Calculer automatiquement les montants des consommations.
4. Déduire le stock à la validation d'une commande.
5. Suivre les mouvements et seuils de stock.
6. Produire des statistiques par jour, semaine et mois.
7. Permettre au patron de consulter les données sur Android en réseau local.

## 7. Hors périmètre du MVP
- Gestion des tables et plans de salle.
- Encaissement, caisse, Mobile Money et rapprochement des paiements.
- Calcul des bénéfices ou marges.
- Gestion des salaires, horaires et ressources humaines.
- Comptabilité avancée, fiscalité et facturation réglementaire.
- Gestion avancée des fournisseurs et commandes d'achat.
- Fidélité, promotions, livraison et commande en ligne.
- Hébergement cloud ou accès distant via Internet.
- Géolocalisation et suivi des serveurs.

## 8. Mesures de réussite
- Une commande courante peut être enregistrée sans saisie de texte obligatoire.
- Le serveur retrouve rapidement un groupe actif.
- Les commandes et totaux sont cohérents après plusieurs ajouts et corrections.
- Le stock est mis à jour de façon fiable à chaque validation.
- Le rapport journalier est disponible sans calcul manuel.
- Le patron peut consulter les données depuis Android sur le réseau local.
- Une coupure réseau entre Android et le PC n'entraîne aucune perte de données côté PC.

## 9. Contraintes et principes
- Application locale, sans dépendance à un serveur Internet.
- Le PC Windows héberge le backend Dart, l’application web et la base SQLite centrale. La version web est servie localement et reste utilisable sans Internet.
- Les appareils Android communiquent avec le backend par le réseau local.
- L'interface serveur doit être rapide, lisible, tactile et utilisable par des personnes peu technophiles.
- Les actions importantes doivent être explicites et les erreurs récupérables.
- Les ventes historiques doivent conserver le prix appliqué au moment de la validation.

## 10. Références de conception
- Ergonomie inspirée de Threads : sobriété, hiérarchie typographique, navigation fluide et contenu lisible.
- Interface métier inspirée des bons logiciels POS : densité utile, actions visibles et parcours courts.
- Palette de référence : orange (#FF6600), blanc, noir profond, gris et surfaces gris très clair.
- Aucun dégradé, aucun effet décoratif « IA », icônes cohérentes (ex. Lucide), ombres discrètes.

## 11. Décisions restant à confirmer
- Politique exacte de clôture et de réouverture d'un groupe.
- Règles d'accès et rôles éventuels sur le PC.
- Fuseau horaire et heure de clôture d'une journée commerciale.
- Gestion des ventes à crédit ou impayées, si nécessaire.
- Mécanisme Windows de création et de configuration du point d’accès Wi-Fi, ainsi que le lancement automatique du service local au démarrage.
