# User Stories et critères d'acceptation
> Version 1.1 · Scénarios du MVP

## 1. Serveur — groupes
### US-01 : créer un groupe
En tant que serveur utilisant la version web sur PC, je veux créer un groupe rapidement afin d'y rattacher les consommations.
- Un identifiant unique est généré automatiquement.
- Le nom et le nombre de personnes sont facultatifs.
- Le groupe apparaît immédiatement dans la liste des groupes actifs.
- La création ne nécessite pas de formulaire long.

### US-02 : retrouver un groupe actif
En tant que serveur utilisant la version web sur PC, je veux retrouver rapidement un groupe afin d'ajouter une commande.
- Les groupes actifs sont visibles en premier.
- La recherche accepte l'identifiant et le nom facultatif.
- Chaque résultat affiche un identifiant, un statut et le total courant.
- L'ouverture du groupe donne accès à son historique.

### US-03 : clôturer un groupe
En tant que serveur utilisant la version web sur PC, je veux clôturer un groupe lorsque sa consommation est terminée.
- La clôture demande une confirmation simple.
- Le groupe passe à l'état clôturé.
- Il n'accepte plus de commande tant qu'il n'est pas réouvert.
- Son historique reste consultable.
- La clôture ne déclenche aucune opération de paiement.

## 2. Serveur — commandes
### US-04 : saisir une commande
En tant que serveur utilisant la version web sur PC, je veux sélectionner rapidement les produits et quantités.
- Les produits disponibles sont visibles par catégorie.
- Une sélection ajoute le produit au panier.
- Les quantités sont ajustables par + et −.
- Le total se recalcule immédiatement.
- Aucun texte n'est obligatoire.

### US-05 : valider une commande
En tant que serveur utilisant la version web sur PC, je veux valider une commande pour l'enregistrer et mettre à jour le stock.
- Le groupe doit être actif.
- Le stock disponible est vérifié.
- La commande et ses lignes sont enregistrées.
- Le stock est déduit dans la même transaction.
- Le total et les prix appliqués sont conservés.
- Un double clic ne crée pas deux commandes.
- Un retour visuel confirme le succès.

### US-06 : ajouter une commande ultérieure
En tant que serveur utilisant la version web sur PC, je veux ajouter une nouvelle commande à un groupe existant.
- Je peux ouvrir un groupe actif.
- Je peux créer une nouvelle commande sans ressaisir les commandes précédentes.
- L'historique conserve chaque commande séparément.
- Le total du groupe inclut toutes ses commandes non annulées.

### US-07 : corriger une erreur
En tant que serveur autorisé, je veux corriger une commande validée par erreur.
- Le système demande une confirmation et un motif.
- L'opération initiale reste consultable.
- Une opération compensatoire est enregistrée.
- Le stock est restauré pour les quantités annulées.
- Les statistiques sont recalculées à partir des opérations valides.

## 3. Responsable — catalogue et stock
### US-08 : ajouter un produit
En tant que responsable, je veux créer un produit disponible à la vente.
- Nom, catégorie et prix de vente sont obligatoires.
- Unité de stock et seuil d'alerte sont configurables.
- Le produit peut être activé ou désactivé.
- Le produit apparaît dans le catalogue de commande s'il est disponible.

### US-09 : approvisionner un produit
En tant que responsable, je veux enregistrer une entrée de stock.
- Je sélectionne le produit et la quantité.
- Le stock augmente immédiatement.
- Un mouvement d'entrée est historisé.
- Le système accepte une conversion de conditionnement si celle-ci est configurée.

### US-10 : enregistrer un retrait ou un inventaire
En tant que responsable, je veux ajuster le stock pour refléter la réalité.
- Le type de mouvement est explicite.
- Un motif est demandé pour les corrections/retraits.
- Le stock courant est mis à jour.
- Le mouvement reste dans l'historique.

### US-11 : recevoir une alerte
En tant que responsable, je veux repérer les produits à réapprovisionner.
- Un produit est signalé lorsque son stock est inférieur ou égal au seuil.
- Un produit épuisé est clairement distingué.
- L'alerte disparaît lorsque le stock repasse au-dessus du seuil.

## 4. Patron — application mobile Android
### US-12 : consulter l'activité
En tant que patron, je veux consulter les ventes du jour, de la semaine et du mois.
- Les indicateurs affichent la période concernée.
- Les données proviennent du serveur local.
- L'application indique si le serveur est inaccessible.
- La dernière actualisation est affichée.

### US-13 : consulter les meilleures ventes
En tant que patron, je veux connaître les produits les plus vendus.
- Le classement affiche produit et quantité vendue.
- La période sélectionnée est explicite.
- Les produits sans vente ne faussent pas le classement.

### US-14 : consulter le stock
En tant que patron, je veux voir les quantités et alertes de stock.
- Le stock courant est affiché par produit.
- Les seuils et ruptures sont visibles.
- La liste peut être filtrée sur les alertes.

## 5. Scénarios de validation transversaux
- Deux groupes différents peuvent être servis sans mélanger leurs commandes.
- Une personne seule peut avoir plusieurs commandes dans son groupe.
- Deux commandes successives du même groupe produisent un historique distinct et un total cumulé.
- Une vente réduit le stock une seule fois.
- Une annulation restaure exactement la quantité annulée.
- Une évolution de prix n'altère pas les anciennes ventes.
- Une perte de Wi-Fi Android n'interrompt pas les opérations du PC.
- Une fermeture inattendue du programme ne doit pas laisser une commande partiellement enregistrée.

## 6. Serveur — accès à la version web installée
### US-15 : lancer l’application depuis le bureau
En tant que serveur, je veux ouvrir l’application depuis une icône sur le bureau afin d’accéder rapidement à l’outil sans manipuler une adresse web.
- L’application est installable depuis un navigateur compatible.
- L’icône lance l’application dans une fenêtre dédiée du navigateur.
- Le service local et l’API sont démarrés ou vérifiés automatiquement.
- Si le service local est indisponible, un message indique clairement quoi faire.
