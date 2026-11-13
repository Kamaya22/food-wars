---
type: mecanique
ordre: 2
resume: Les six saveurs qui décrivent un plat, et comment elles sont bornées
phases: [planning, execution, judgment]
sources: [core/stats.gd, core/systems/stat_engine.gd, core/systems/dish.gd]
aliases: [Stats, Saveurs]
tags: [food-wars/mecanique]
---
# Stats et saveurs

Tout ce qui entre dans un plat (ingrédients, actions, cartes, événements) se résume à des
modifications de **six stats entières** (`Stats.KEYS`) :

| Stat | Apportée aujourd'hui par | Compte au jugement ? |
|---|---|:-:|
| `umami` | tomate, bœuf, *Cuire*, *Assaisonner*, carte *Umami+* | ✅ × 1.5 |
| `gras` | bœuf | ✅ × 0.5 |
| `sucre` | sucre, *Assaisonner* | ❌ |
| `acide` | tomate, citron, carte *Sabotage* (et *Cuire* en retire) | ❌ |
| `texture` | *Mixer* | ❌ |
| `amer` | rien | ❌ |

> [!warning] Quatre saveurs sur six ne rapportent rien
> Seuls `umami` et `gras` sont des [[Jugement et score|critères de jugement]]. Les quatre
> autres stats sont calculées et affichées, mais ne changent pas le score. Elles sont là
> pour un futur équilibrage : les critères sont du contenu, ajouter
> `{id: acide, weight: -1}` à `criteria.yaml` suffirait à pénaliser l'acidité.

## Comment un plat est calculé

`Dish.compute` refait le calcul complet à chaque fois qu'on le demande. Il n'y a pas de
cache : la valeur affichée est toujours à jour.

```mermaid
flowchart LR
  Z["Stats à zéro"] --> S1["+ stats de chaque ingrédient"]
  S1 --> S2["+ effet de chaque action TERMINÉE,<br/>dans l'ordre de la timeline,<br/>bornée à ±50 à chaque pas"]
  S2 --> S3["+ modificateurs du joueur<br/>(cartes, événements)"]
  S3 --> S4["borne finale à ±50"]
  S4 --> D(["Plat"])
```

Trois conséquences :

1. **Seules les actions terminées comptent.** Pendant le planning, le plat affiché ne
   reflète que les ingrédients et les cartes. Les actions s'y ajoutent une à une pendant
   l'exécution (voir [[Timeline et actions]]).
2. **L'ordre des actions ne change presque rien.** Les effets s'additionnent ; l'ordre
   ne compte que si une stat touche la borne de ±50 en cours de route, ce que le contenu
   actuel n'atteint jamais.
3. **Les cartes ne peuvent pas « percer » la borne.** Un plat à 50 d'umami reste à 50,
   même avec une carte *Umami+*.

Il existe deux bornes distinctes. Les stats d'un ingrédient sont bornées à **±99** au
chargement du contenu (`IngredientRes.from_dict`). Le plat, lui, est borné à **±50**
(`StatEngine.STAT_MIN/MAX`).

## Écarts

- [ecart:: Rendements décroissants] : [design:: question ouverte, « diminishing returns sur stacking de stats »] · [code:: addition pure, plafonnée à ±50]
