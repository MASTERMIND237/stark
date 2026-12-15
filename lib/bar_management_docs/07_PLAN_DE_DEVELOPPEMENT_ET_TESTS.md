# Plan de développement et stratégie de tests
> Version 1.1 · Feuille de route MVP

## 1. Objectif
Construire le MVP par incréments testables. Ne pas commencer par les graphiques ou l'habillage visuel : sécuriser d'abord le modèle métier, les commandes et le stock.

## 2. Phases de réalisation

### Phase 0 — Validation technique
- Créer un prototype de l’interface web installable (PWA) sur PC Windows.
- Démarrer un serveur HTTP Dart local servant l’API et les fichiers de l’application web.
- Lire/écrire dans SQLite via Drift.
- Vérifier l'activation du hotspot Windows.
- Connecter un téléphone Android au PC et appeler `/health`.
**Livrable :** preuve de faisabilité réseau et technique.

### Phase 1 — Fondations
- Initialiser le dépôt et les environnements.
- Définir conventions, architecture et gestion des erreurs.
- Configurer SQLite, migrations et repositories.
- Implémenter catégories et produits.
**Livrable :** catalogue persistant et testable.

### Phase 2 — Groupes et commandes
- Créer/lister/rechercher les groupes.
- Gérer leur statut actif/clôturé.
- Construire l'écran de prise de commande.
- Ajouter plusieurs commandes à un groupe.
- Enregistrer les prix historiques et calculer les totaux.
**Livrable :** parcours complet de commande sans stock.

### Phase 3 — Stock
- Implémenter mouvements et seuils.
- Ajouter les entrées, retraits et corrections.
- Lier validation de commande et déduction dans une transaction.
- Gérer les annulations et restaurations.
**Livrable :** commandes et inventaire cohérents.

### Phase 4 — Statistiques dans la version web (PC)
- Calculer ventes par jour/semaine/mois.
- Calculer quantités vendues et top produits.
- Afficher activité et rapports.
- Vérifier les règles de période et d'annulation.
**Livrable :** tableau de bord fiable.

### Phase 5 — Application mobile Android
- Créer le parcours de connexion au PC.
- Implémenter état de connexion et dernière synchronisation.
- Afficher dashboard, groupes, commandes et stock en lecture seule.
**Livrable :** consultation du patron sur le réseau local.

### Phase 6 — Stabilisation et livraison
- Tester sauvegarde/restauration.
- Tester coupures réseau et redémarrages.
- Corriger les problèmes UX observés avec un serveur.
- Préparer l’installation PWA sur PC Windows et l’APK Android.
- Rédiger un guide d'utilisation court.
**Livrable :** MVP installable et utilisable.

### Vérifications complémentaires spécifiques à la PWA
- Vérifier l’installation depuis le navigateur cible (Chrome ou Edge).
- Vérifier l’ouverture en fenêtre autonome depuis le raccourci bureau.
- Vérifier le lancement automatique du service Dart après redémarrage Windows.
- Vérifier le fonctionnement local sans Internet et le comportement si le service est arrêté.

## 3. Priorités UX à tester avec un utilisateur réel
- Temps nécessaire pour créer un groupe.
- Temps nécessaire pour enregistrer une commande de plusieurs produits.
- Facilité à retrouver un groupe parmi plusieurs groupes actifs.
- Risque de sélectionner le mauvais groupe.
- Compréhension de la validation et des corrections.
- Lisibilité en environnement de bar (éclairage, distance, bruit, rythme).
- Utilisation avec souris et écran tactile.

## 4. Tests fonctionnels indispensables
### Groupes
- Créer un groupe sans nom.
- Créer un groupe d'une personne.
- Créer plusieurs groupes actifs.
- Clôturer et consulter un groupe.
- Vérifier qu'un groupe clôturé refuse une commande.

### Commandes
- Ajouter un produit et modifier sa quantité.
- Valider plusieurs lignes.
- Ajouter une deuxième commande au même groupe.
- Vérifier le cumul des totaux.
- Changer le prix catalogue et vérifier l'historique.
- Double cliquer sur valider et vérifier l'absence de doublon.
- Annuler une commande et vérifier la traçabilité.

### Stock
- Approvisionner, retirer et corriger.
- Déduire une vente une seule fois.
- Refuser une commande en stock insuffisant.
- Restaurer le stock après annulation.
- Déclencher et lever une alerte de seuil.
- Vérifier la cohérence après redémarrage.

### Statistiques
- Comparer les totaux calculés avec un jeu de données connu.
- Vérifier les périodes jour/semaine/mois.
- Exclure les commandes annulées du chiffre d'affaires net enregistré.
- Vérifier les quantités vendues par produit.
- Vérifier que les ventes historiques gardent leur prix.

### Réseau
- Connecter Android au hotspot du PC.
- Consulter les données.
- Couper le Wi-Fi Android puis reconnecter.
- Arrêter/redémarrer le backend.
- Vérifier que la version web sur PC continue à fonctionner sans Android.

## 5. Conditions minimales de livraison
- Toutes les fonctions MVP du cahier des charges sont testées.
- Aucune commande validée ne peut être comptabilisée deux fois.
- Stock et commandes restent cohérents en cas d'erreur.
- Les statistiques sont vérifiables par calcul manuel sur un échantillon.
- Les sauvegardes sont restaurables.
- L'interface principale a été testée avec au moins un serveur non technophile.
- Le patron peut consulter les données depuis Android sur le réseau local.

## 6. Consignes pour l'agent de développement
- Lire tous les documents avant de coder.
- Ne pas ajouter de fonctionnalités hors périmètre sans validation.
- Respecter le modèle de consommation défini : aucune logique de table physique.
- Ne pas intégrer de paiement ni de calcul de bénéfice.
- Ne pas exposer SQLite directement sur le réseau.
- Implémenter les règles métier côté backend, pas uniquement dans l'interface.
- Ajouter des tests pour chaque règle métier critique.
- En cas d'ambiguïté, documenter la question et demander une décision plutôt que d'inventer.
