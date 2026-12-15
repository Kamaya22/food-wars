---
type: mecanique
ordre: 9
resume: Un duel complet calculé pas à pas, de la composition au verdict
phases: [planning, execution, judgment]
sources: [core/systems/dish.gd, core/systems/judgment_engine.gd]
aliases: [Exemple, Duel commenté]
tags: [food-wars/mecanique]
---
# Exemple chiffré

Un duel entre deux styles de cuisine. Les chiffres ont été recalculés avec les règles
exactes de `Dish.compute` et `JudgmentEngine`, et le contenu de novembre 2026.

## Planning

| | Joueur A — « bœuf mijoté » | Joueur B — « salade acidulée » |
|---|---|---|
| Ingrédients | Bœuf ×3, Sucre | Tomate ×3, Citron ×2 |
| Budget | 9 + 1 = **10 / 10** | 6 + 2 = **8 / 10** |
| Timeline | Cuire ×6 (270 s) | Assaisonner, Cuire, Mixer, Cuire, Assaisonner, Mixer (160 s) |
| Carte jouée | *Umami+* sur lui-même, dès le planning | *Sabotage* sur A pendant une cuisson |

## Le plat de A, étape par étape

| Étape | umami | sucre | acide | gras | Score |
|---|:-:|:-:|:-:|:-:|:-:|
| Ingrédients seuls | 15 | 6 | 0 | 9 | 27.0 |
| + 6 × Cuire | 27 | 6 | −6 | 9 | 45.0 |
| + *Umami+* | 29 | 6 | −6 | 9 | **48.0** |
| + *Sabotage* reçu | 29 | 6 | −4 | 9 | **48.0** |

Le sabotage fait passer l'acidité de A de −6 à −4, sans effet sur le score (voir
l'avertissement dans [[Cartes]]).

## Le plat de B

| Étape | umami | sucre | acide | texture | Score |
|---|:-:|:-:|:-:|:-:|:-:|
| Ingrédients seuls | 9 | 0 | 22 | 0 | 13.5 |
| + toute la timeline | 15 | 2 | 20 | 6 | **22.5** |

## Où vont les points

```mermaid
pie showData
  title Score de A (48 points)
  "Ingrédients (umami)" : 22.5
  "Ingrédients (gras)" : 4.5
  "Cuissons" : 18
  "Carte Umami+" : 3
```

## Verdict

```mermaid
flowchart LR
  A["A : 1.5 × 29 + 0.5 × 9<br/><b>48.0</b>"] --> V{48.0 vs 22.5}
  B["B : 1.5 × 15 + 0.5 × 0<br/><b>22.5</b>"] --> V
  V --> W(["A gagne"])
```

> [!example] Ce que l'exemple montre
> - B perd avant même la première seconde d'exécution : son panier vaut 13.5 contre 27.
>   Le planning décide l'essentiel du match.
> - Les deux points de budget que B n'a pas dépensés auraient pu lui rapporter quelque
>   chose : un budget non dépensé est perdu.
> - L'acidité (20 chez B) est la stat la plus forte du duel, et elle ne vaut rien. Tant
>   que les critères se limitent à umami et gras, la « salade acidulée » ne peut pas gagner.
