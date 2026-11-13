---
type: mecanique
ordre: 3
resume: Le budget, les ingrédients et les limites du planning
phases: [planning]
sources: [core/game_core.gd, content/source/ingredients.yaml, content/source/match_config.yaml]
aliases: [Ingrédients, Budget, Planning]
tags: [food-wars/mecanique]
---
# Composer son plat

Pendant le [[Déroulé d'un match|planning]], chaque joueur remplit son plan de travail sous
deux contraintes : un **budget de 10 points** et **6 ingrédients au maximum**.

## Les ingrédients

> [!note] Instantané du contenu
> Recopié depuis `content/source/ingredients.yaml` le 2026-11-13. C'est le YAML qui fait
> foi : Obsidian ne peut pas le lire directement.

| Ingrédient | Coût | Stats | Tags | Valeur au jugement | Valeur par point de budget |
|---|:-:|---|---|:-:|:-:|
| Bœuf | 3 | umami 5, gras 3 | viande | 9.0 | **3.0** |
| Tomate | 2 | umami 3, acide 4 | légume, frais | 4.5 | 2.25 |
| Sucre | 1 | sucre 6 | base | 0 | 0 |
| Citron | 1 | acide 5 | fruit | 0 | 0 |

La valeur au jugement vaut `umami × 1.5 + gras × 0.5`, avec les critères actuels (voir
[[Jugement et score]]).

## Les règles appliquées par l'hôte

| Intention | Refusée si… | Effet |
|---|---|---|
| `add_ingredient` | l'ingrédient n'existe pas · 6 ingrédients déjà posés · coût > budget restant | ajouté en fin de liste, budget débité |
| `remove_ingredient(index)` | l'index est hors liste | retiré, **budget remboursé** en entier |
| `add_action` | l'action n'existe pas · 6 actions déjà posées | ajoutée en fin de [[Timeline et actions\|timeline]] |
| `remove_action(index)` | l'index est hors liste | retirée |

- **On peut prendre plusieurs fois le même ingrédient.** Trois bœufs sont un choix légal.
- **Aucun minimum n'est imposé.** Un plat vide est accepté et finit avec un score de 0.
- Le budget non dépensé est perdu : il ne rapporte rien au jugement.

> [!example] Le meilleur panier possible aujourd'hui
> Avec 10 points, *3 bœufs* (9 points), *2 bœufs + 2 tomates* (10 points) et *3 bœufs +
> 1 sucre* atteignent tous **45 points** une fois cuits six fois. C'est le maximum sans
> cartes : le bœuf domine, et le sucre ou le citron ne servent qu'à remplir. Le calcul
> pas à pas est dans [[Exemple chiffré]].

## Écarts

- [ecart:: Minimum d'ingrédients] : [design:: 3 à 6 ingrédients par joueur] · [code:: seul le maximum de 6 est vérifié ; le min de la config est chargé mais jamais lu]
- [ecart:: Budget d'ingrédients] : [design:: null, « à définir »] · [code:: 10 points dans match_config.yaml]
