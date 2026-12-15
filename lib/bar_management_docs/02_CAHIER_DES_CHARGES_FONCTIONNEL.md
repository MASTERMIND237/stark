# Cahier des charges fonctionnel — MVP
> Version 1.1 · Référence fonctionnelle

## 1. Périmètre
Le MVP comprend : groupes, commandes, catalogue produits, stock, statistiques et consultation Android. L’interface opérationnelle du serveur est une application web installable sur PC Windows. Les paiements et les bénéfices sont exclus.

## 2. Gestion des groupes
### Fonctions
- Créer un groupe en un geste.
- Générer automatiquement un identifiant unique et lisible.
- Ajouter facultativement un nom ou une indication courte (ex. « amis de Paul »).
- Enregistrer facultativement le nombre de personnes.
- Afficher les groupes actifs en premier.
- Rechercher un groupe actif par identifiant ou nom.
- Ouvrir un groupe pour consulter son historique et son total.
- Clôturer un groupe.
- Consulter les groupes clôturés dans l'historique.

### Règles
- Un groupe représente une unité de consommation, pas une table.
- Une personne seule est un groupe valide.
- Un groupe peut contenir plusieurs commandes.
- Plusieurs groupes peuvent être actifs en même temps.
- Un groupe clôturé ne reçoit plus de nouvelles commandes, sauf réouverture explicitement autorisée.
- La clôture ne signifie pas que le paiement a été vérifié : le logiciel ne gère pas les paiements.

## 3. Gestion des commandes
### Fonctions
- Démarrer une commande depuis un groupe actif.
- Afficher les produits par catégories et/ou favoris.
- Ajouter un produit au panier par toucher/clic.
- Modifier les quantités avec des contrôles + et −.
- Retirer une ligne avant validation.
- Afficher le sous-total et le total avant validation.
- Valider en une action claire.
- Ajouter une nouvelle commande au même groupe ultérieurement.
- Consulter chaque commande validée et l'historique du groupe.
- Corriger une commande validée selon les règles d'annulation/correction.
- Afficher les commandes récentes et les groupes actifs.

### Règles
- Une commande validée est conservée dans l'historique.
- La validation enregistre les lignes, quantités et prix unitaires appliqués.
- Le total est calculé par le système, jamais saisi manuellement.
- La validation déclenche la sortie de stock dans une transaction cohérente.
- Une commande validée ne doit pas être modifiée silencieusement.
- Toute annulation ou correction après validation est tracée avec motif, date et utilisateur/appareil lorsque disponible.
- Une annulation restaure le stock correspondant.
- Le système doit empêcher une validation qui ferait passer le stock sous zéro, sauf décision métier ultérieure contraire.

## 4. Catalogue produits
### Fonctions
- Créer, modifier et désactiver un produit.
- Définir son nom, sa catégorie, son prix de vente et son unité de stock.
- Définir un seuil minimal d'alerte.
- Définir si le produit est disponible à la vente.
- Afficher les produits disponibles dans l'écran de commande.
- Conserver les références historiques même si un produit est désactivé.

### Hors périmètre
- Prix d'achat et calcul de marge.
- Gestion de recettes ou de produits composés.
- Gestion de fournisseurs.

## 5. Gestion du stock
### Fonctions
- Consulter le stock courant par produit.
- Enregistrer un approvisionnement (entrée).
- Enregistrer un retrait ou une perte (sortie manuelle).
- Enregistrer une correction d'inventaire.
- Déduire automatiquement le stock à la validation d'une commande.
- Restaurer le stock lors d'une annulation validée.
- Afficher l'historique des mouvements.
- Signaler un stock inférieur ou égal au seuil minimal.
- Signaler un produit épuisé.

### Règles
- Les mouvements sont historisés et ne sont pas effacés.
- Chaque mouvement indique produit, quantité, type, date et motif si nécessaire.
- Les quantités sont exprimées dans une unité de base cohérente (ex. bouteille).
- Les conditionnements d'approvisionnement (casier/carton) pourront être convertis en unités de base.
- Une commande ne peut pas être validée si le stock disponible est insuffisant.
- Les opérations de stock et de validation de commande doivent être atomiques.

## 6. Ventes et statistiques
### Indicateurs
- Chiffre d'affaires des commandes validées.
- Nombre de commandes validées.
- Quantités vendues par produit.
- Produits les plus et moins vendus.
- Répartition par catégorie.
- Montant moyen par commande.
- Évolution des ventes sur une période.
- Groupes actifs et historique des groupes.

### Périodes
- Aujourd'hui / journée commerciale.
- Semaine.
- Mois.
- Période personnalisée, si cela reste simple à implémenter.

### Règles
- Les statistiques reposent sur les commandes validées, moins les annulations/corrections tracées.
- Le chiffre d'affaires calculé est une valeur de ventes enregistrées, pas une preuve d'encaissement.
- Aucun bénéfice, coût d'achat ou rapprochement de paiement n'est calculé.
- Les prix historiques restent inchangés si le prix catalogue évolue.

## 7. Application mobile Android du patron
- Connexion au serveur local du PC.
- Consultation du chiffre d'affaires et des volumes sur les périodes disponibles.
- Consultation des produits les plus vendus.
- Consultation des groupes et commandes en cours.
- Consultation du stock et des alertes.
- Actualisation manuelle et actualisation périodique raisonnable.
- Indication claire de l'état de connexion et de la date de dernière synchronisation.
- Aucune écriture métier critique depuis Android dans le MVP.

## 8. Exigences transversales
- Fonctionnement de la version web locale sur le PC Windows sans Internet.
- Base de données centrale sur le PC.
- Gestion des erreurs réseau côté Android.
- Sauvegarde et restauration de la base.
- Horodatage cohérent et affichage lisible des dates.
- Confirmation uniquement pour les actions risquées (annulation, clôture, correction).
- Protection contre les doubles validations dues à un double clic.
- Journalisation des opérations sensibles.

## 9. Exclusions explicites
Pas de gestion de paiement cash/Mobile Money, de caisse, de bénéfice, de salaires, de comptabilité, de tables, ni de fournisseurs avancés.
