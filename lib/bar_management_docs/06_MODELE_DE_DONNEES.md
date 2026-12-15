# Modèle de données — MVP
> Version 1.1 · Modèle conceptuel initial pour SQLite

## 1. Principes
- Le groupe est l'unité de consommation.
- Une commande appartient à un seul groupe.
- Une commande contient une ou plusieurs lignes.
- Les mouvements de stock sont historisés.
- Les ventes conservent les prix appliqués à la validation.
- Les paiements et bénéfices ne sont pas modélisés dans le MVP.

## 2. Entités principales

### `groups`
| Champ | Type indicatif | Règle |
|---|---|---|
| id | TEXT/UUID | PK |
| display_number | INTEGER | Numéro lisible unique |
| name | TEXT nullable | Nom facultatif |
| people_count | INTEGER nullable | Effectif facultatif, >= 1 si renseigné |
| status | TEXT | `active` / `closed` |
| created_at | DATETIME | Création |
| closed_at | DATETIME nullable | Clôture |

### `products`
| Champ | Type indicatif | Règle |
|---|---|---|
| id | TEXT/UUID | PK |
| name | TEXT | Obligatoire |
| category_id | TEXT | FK |
| sale_price | INTEGER | Prix en unité monétaire mineure ou FCFA entier, >= 0 |
| stock_unit | TEXT | Ex. bouteille, canette |
| stock_quantity | INTEGER | Stock courant, >= 0 |
| low_stock_threshold | INTEGER | Seuil >= 0 |
| is_available | BOOLEAN | Visible à la vente |
| created_at | DATETIME | Création |
| updated_at | DATETIME | Mise à jour |

### `categories`
| Champ | Type indicatif | Règle |
|---|---|---|
| id | TEXT/UUID | PK |
| name | TEXT | Unique |
| sort_order | INTEGER | Ordre d'affichage |
| is_active | BOOLEAN | Catégorie active |

### `orders`
| Champ | Type indicatif | Règle |
|---|---|---|
| id | TEXT/UUID | PK |
| group_id | TEXT | FK vers groups |
| order_number | INTEGER/TEXT | Référence lisible |
| status | TEXT | `validated` / `cancelled` |
| total_amount | INTEGER | Total calculé |
| created_at | DATETIME | Date de création |
| validated_at | DATETIME | Validation |
| cancelled_at | DATETIME nullable | Annulation |
| cancellation_reason | TEXT nullable | Motif |

### `order_items`
| Champ | Type indicatif | Règle |
|---|---|---|
| id | TEXT/UUID | PK |
| order_id | TEXT | FK vers orders |
| product_id | TEXT | FK vers products |
| product_name_snapshot | TEXT | Nom au moment de la vente |
| quantity | INTEGER | > 0 |
| unit_price_snapshot | INTEGER | Prix appliqué |
| line_total | INTEGER | Quantité × prix |

### `inventory_movements`
| Champ | Type indicatif | Règle |
|---|---|---|
| id | TEXT/UUID | PK |
| product_id | TEXT | FK vers products |
| movement_type | TEXT | `sale`, `restock`, `withdrawal`, `adjustment`, `reversal` |
| quantity_delta | INTEGER | Positif ou négatif |
| quantity_after | INTEGER | Stock après mouvement |
| order_id | TEXT nullable | Commande liée si vente/annulation |
| reason | TEXT nullable | Motif |
| created_at | DATETIME | Date |
| source | TEXT | Origine de l'opération |

### `app_settings`
- `key` : clé unique.
- `value` : valeur sérialisée.
- Paramètres métier : devise, fuseau horaire, heure de début de journée commerciale, etc.

## 3. Relations
- `categories` 1 → N `products`.
- `groups` 1 → N `orders`.
- `orders` 1 → N `order_items`.
- `products` 1 → N `order_items`.
- `products` 1 → N `inventory_movements`.
- `orders` 1 → N `inventory_movements` lorsque le mouvement est lié à une vente ou à une annulation.

## 4. Règles d'intégrité
- Une commande appartient toujours à un groupe existant.
- Une commande validée contient au moins une ligne.
- Quantité et prix unitaire sont enregistrés comme entiers pour éviter les erreurs d'arrondi.
- Le total d'une commande est la somme des lignes.
- La quantité de stock ne peut pas devenir négative dans le MVP.
- Les produits déjà vendus ne sont pas supprimés physiquement : ils sont désactivés.
- Une commande annulée reste conservée.
- Un mouvement de stock n'est jamais supprimé ; une correction crée un nouveau mouvement.
- Le changement du prix produit n'altère pas `unit_price_snapshot`.

## 5. Transaction de validation d'une commande
Dans une transaction SQLite :
1. Vérifier que le groupe est actif.
2. Vérifier que les produits sont disponibles.
3. Vérifier le stock de chaque produit.
4. Créer la commande et ses lignes avec les snapshots de prix/nom.
5. Décrémenter le stock.
6. Créer un mouvement `sale` pour chaque produit.
7. Valider la transaction.
En cas d'échec à une étape, annuler toute la transaction.

## 6. Transaction d'annulation
1. Vérifier que la commande peut être annulée.
2. Enregistrer le motif et le statut annulé.
3. Restaurer les quantités correspondantes.
4. Créer les mouvements `reversal`.
5. Valider l'ensemble dans une transaction.

## 7. Points à préciser avant le schéma SQL final
- Gestion de produits vendus à l'unité et approvisionnés par casier/carton.
- Autorisation de stock négatif (recommandation : non).
- Politique de réouverture d'un groupe clôturé.
- Conservation des commandes après clôture.
- Heure de début et fin de journée commerciale.
- Utilisation éventuelle de comptes utilisateurs et journal d'audit.
