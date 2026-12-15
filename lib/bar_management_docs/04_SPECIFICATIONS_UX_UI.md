# Spécifications UX/UI
> Version 1.1 · Direction ergonomique et écrans du MVP

## 1. Objectif UX
Concevoir un outil de service rapide pour des serveurs non technophiles. La priorité est la vitesse d'exécution, la lisibilité et la prévention des erreurs. L'interface ne doit pas imposer de saisie ou d'étapes qui n'apportent pas de valeur.

## 2. Direction artistique
### Références
- Threads (Meta) : sobriété, typographie, fluidité, hiérarchie et navigation.
- Logiciels POS professionnels : densité fonctionnelle maîtrisée, commandes accessibles et retours immédiats.
- Ne pas reproduire l'interface sociale de Threads littéralement : adapter son langage visuel au métier.

### Palette
- Orange principal : `#FF6600`.
- Texte principal : `#171717`.
- Texte secondaire : `#737373`.
- Fond : `#FFFFFF`.
- Surface secondaire : `#F5F5F5`.
- Bordures : gris clair neutre.
- Couleurs d'état : vert pour succès, ambre pour avertissement, rouge pour erreur.

### Règles visuelles
- Aucun dégradé.
- Aucun effet « interface IA » ou décoration gratuite.
- Typographie sans-serif moderne (Inter ou équivalent).
- Icônes cohérentes issues d'une même famille (Lucide recommandé).
- Pas d'emoji comme icônes d'interface.
- Ombres très discrètes ; préférer les séparations et les contrastes.
- Espacements constants, alignements nets et hiérarchie évidente.
- Contraste suffisant et zones tactiles généreuses.
- Orange réservé aux actions principales, sélections et accents utiles.

## 3. Principes d'interaction
- Une action principale évidente par écran.
- Réduire les étapes pour créer un groupe et valider une commande.
- Favoriser les boutons et choix visuels plutôt que la saisie clavier.
- Afficher le total en permanence dans le parcours de commande.
- Les produits fréquemment vendus sont rapidement accessibles.
- Les retours d'action sont immédiats et compréhensibles.
- Pas de confirmation pour chaque action bénigne.
- Confirmation pour annulation, correction de stock et clôture.
- Prévoir des états vides, chargement, erreur et absence de connexion.
- Éviter les fenêtres modales en cascade.

## 4. Interface web sur PC — navigation
Navigation principale recommandée :
1. Activité
2. Groupes
3. Produits
4. Stock
5. Statistiques
6. Paramètres

La prise de commande doit être accessible depuis un groupe actif et depuis l'action « Nouveau groupe ».

## 5. Écrans de la version web (PC)
### 5.1 Activité
- Résumé des ventes du jour.
- Nombre de commandes validées.
- Groupes actuellement actifs.
- Alertes de stock.
- Activité récente.
- Accès direct à « Nouveau groupe ».

### 5.2 Groupes
- Liste des groupes actifs, puis accès à l'historique.
- Identifiant visible, nom facultatif, heure de création, nombre de commandes et total.
- Recherche rapide.
- Action de création immédiatement accessible.
- Filtres simples : actifs / clôturés.

### 5.3 Détail d'un groupe
- Identifiant et statut.
- Nombre de personnes si renseigné.
- Total cumulé.
- Historique chronologique des commandes.
- Action « Nouvelle commande » très visible.
- Action « Clôturer le groupe ».

### 5.4 Prise de commande
- Catalogue organisé par catégories.
- Produits affichés sous forme de boutons/cartes simples, avec nom et prix.
- Produits favoris/fréquemment vendus en accès direct.
- Panier visible sans navigation supplémentaire.
- Quantité ajustable avec + et −.
- Total clairement affiché.
- Bouton principal « Valider la commande ».
- Afficher les ruptures et empêcher la sélection des produits indisponibles.

### 5.5 Produits
- Liste avec nom, catégorie, prix, statut et stock courant.
- Création/modification simple.
- Désactivation plutôt que suppression si le produit a déjà été utilisé.

### 5.6 Stock
- Liste des produits et quantités.
- Alertes faibles/épuisés mises en évidence.
- Actions : approvisionner, retirer, corriger.
- Historique des mouvements accessible.

### 5.7 Statistiques
- Sélecteur de période : jour, semaine, mois.
- Chiffre d'affaires enregistré.
- Nombre de commandes.
- Quantités vendues.
- Top produits et répartition par catégorie.
- Graphiques simples, lisibles et non décoratifs.

## 6. Application mobile Android — patron
- Vue synthétique adaptée au mobile.
- Chiffre d'affaires enregistré et nombre de commandes.
- Sélecteur jour/semaine/mois.
- Produits les plus vendus.
- Groupes actifs et commandes récentes.
- Stock faible et produits épuisés.
- État de connexion au PC et heure de dernière synchronisation.
- Consultation seule dans le MVP.

## 7. Installation et comportement de la PWA
- Prévoir un manifeste web (nom, icônes, couleurs et mode d’affichage).
- L’installation est proposée via le navigateur compatible ; l’application doit s’ouvrir en fenêtre autonome lorsque le navigateur le permet.
- Prévoir un écran ou message clair si l’API locale n’est pas démarrée.
- Le cache PWA peut conserver les ressources de l’interface, mais ne doit jamais faire croire qu’une opération métier a été enregistrée hors connexion.
- Les commandes et opérations de stock nécessitent une connexion active au backend local.

## 8. Ergonomie et accessibilité
- Boutons assez grands pour une utilisation tactile rapide.
- Libellés explicites, vocabulaire courant.
- Éviter les icônes seules pour les actions non évidentes.
- Tailles de texte lisibles à distance normale.
- États actif/inactif distingués autrement que par la couleur seule.
- Parcours de commande utilisable dans un navigateur sur PC, avec souris, clavier et écran tactile.

## 9. Livrables design attendus
- Arborescence de navigation.
- Wireframes basse fidélité des écrans web (PC) et Android.
- Prototype du parcours : créer groupe → commande → valider → nouvelle commande → clôturer.
- Design system léger : couleurs, typographie, espacements, boutons, champs, badges, listes et états.
