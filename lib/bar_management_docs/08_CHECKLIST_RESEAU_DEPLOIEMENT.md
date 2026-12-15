# Checklist réseau et déploiement local

> À vérifier avant de connecter l’application Android du patron au PC du bar.

## 1. Réseau local

- [ ] Choisir le mode de connexion :
  - [ ] point d’accès Wi‑Fi créé par le PC Windows ; ou
  - [ ] routeur Wi‑Fi existant auquel le PC et le téléphone se connectent.
- [ ] Vérifier que le PC et le téléphone sont sur le même réseau local.
- [ ] Vérifier que l’accès Internet n’est pas considéré comme obligatoire : Stark doit fonctionner sans Internet.
- [ ] Noter le nom du réseau Wi‑Fi et son mot de passe.
- [ ] Éviter un réseau invité qui empêcherait les appareils de communiquer entre eux.

## 2. Point d’accès Windows, si le PC crée le réseau

- [ ] Ouvrir **Paramètres → Réseau et Internet → Point d’accès mobile**.
- [ ] Choisir la connexion à partager.
- [ ] Choisir le partage par Wi‑Fi.
- [ ] Configurer le nom du réseau et le mot de passe.
- [ ] Activer le point d’accès mobile.
- [ ] Vérifier qu’un téléphone peut rejoindre le réseau.
- [ ] Vérifier si le point d’accès doit être réactivé après un redémarrage Windows.
- [ ] Ne pas dépendre d’une activation automatique avant d’avoir validé les droits Windows et la carte Wi‑Fi.

## 3. Backend sur le PC

- [ ] Démarrer le backend Stark.
- [ ] Vérifier l’endpoint local : `http://127.0.0.1:8080/health`.
- [ ] Faire écouter le serveur sur toutes les interfaces locales (`0.0.0.0`).
- [ ] Identifier l’adresse IPv4 du PC sur le réseau du bar, par exemple `192.168.x.x`.
- [ ] Tester depuis le téléphone : `http://ADRESSE_DU_PC:8080/health`.
- [ ] Afficher cette adresse dans l’interface PC.
- [ ] Prévoir un QR code contenant l’adresse du serveur pour simplifier la configuration Android.

## 4. Pare-feu Windows

- [ ] Autoriser le port du backend, actuellement `8080`, sur le réseau privé uniquement.
- [ ] Refuser l’exposition du port sur les réseaux publics.
- [ ] Tester l’accès depuis le téléphone après activation de la règle.
- [ ] Documenter la procédure de suppression ou de modification de la règle.

## 5. Application Android

- [ ] Prévoir un écran de configuration de l’adresse du serveur.
- [ ] Ajouter un bouton de test de connexion.
- [ ] Afficher clairement : connecté, serveur inaccessible ou adresse invalide.
- [ ] Afficher la date et l’heure de la dernière synchronisation.
- [ ] Prévoir une actualisation manuelle.
- [ ] Ne jamais considérer une donnée comme synchronisée sans réponse confirmée du backend.

## 6. Résilience

- [ ] Vérifier que le serveur continue à fonctionner si le téléphone se déconnecte.
- [ ] Redémarrer le backend et vérifier que la base SQLite est conservée.
- [ ] Redémarrer le PC et vérifier la procédure de relance.
- [ ] Tester une coupure Wi‑Fi pendant une consultation Android.
- [ ] Tester une coupure pendant une validation de commande depuis le PC.
- [ ] Mettre en place une sauvegarde locale quotidienne de la base.
- [ ] Tester une restauration sur une copie de la base.

## 7. Sécurité minimale

- [ ] Ne jamais exposer le backend sur Internet.
- [ ] Ajouter un mécanisme de jumelage ou un jeton d’accès avant la livraison.
- [ ] Limiter les routes Android à la consultation dans le MVP.
- [ ] Ne pas exposer directement le fichier SQLite au réseau.
- [ ] Vérifier que les journaux ne contiennent pas de mot de passe Wi‑Fi ou de jeton secret.

## 8. Validation finale sur site

- [ ] PC Windows démarré.
- [ ] Réseau Wi‑Fi disponible.
- [ ] Backend démarré.
- [ ] Adresse IP affichée ou QR code disponible.
- [ ] Téléphone connecté au même réseau.
- [ ] `/health` accessible depuis le téléphone.
- [ ] Dashboard Android accessible.
- [ ] Une coupure du téléphone ne bloque pas la prise de commande sur le PC.

### Note importante

Le point d’accès Windows n’est nécessaire que si le PC doit créer lui-même le réseau Wi‑Fi. Avec un routeur existant, le PC et le téléphone peuvent simplement rejoindre le même réseau local. Internet n’est pas requis pour les opérations quotidiennes.




### rien a voir, ca c'est pour l'implementation .
### Fonctionnalités backend encore absentes du frontend
- création et modification complète des produits ;
- activation/désactivation d’un produit ;
- retrait manuel de stock ;
- correction d’inventaire ;
- historique des mouvements de stock ;
- filtres de stock faible et produits épuisés ;
- consultation des groupes clôturés ;
- réouverture d’un groupe ;
- sélection des périodes statistiques jour/semaine/mois ;
- sauvegarde et restauration de la base ;
- paramètres de l’application ;
- authentification, volontairement laissée de côté pour le moment.