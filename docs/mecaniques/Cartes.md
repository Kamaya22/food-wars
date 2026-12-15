---
type: mecanique
ordre: 5
resume: Le deck, la pioche, les cartes globales et contextuelles, le ciblage
phases: [planning, execution]
sources: [core/systems/card_resolver.gd, core/systems/effect_resolver.gd, core/game_core.gd, content/source/cards.yaml]
aliases: [Cartes, Deck]
tags: [food-wars/mecanique]
---
# Cartes

Les cartes sont la seule façon d'agir pendant l'exécution, et la seule façon de toucher
au plat de l'adversaire.

## Deck, main et pioche

```mermaid
flowchart LR
  ALL["Toutes les cartes du contenu<br/>(triées par id)"] -- "20 tirages AVEC remise<br/>par le Rng seedé" --> DECK[("Deck : 20 cartes")]
  DECK -- "2 premières<br/>au début du match" --> HAND[Main]
  DECK -- "1 de plus à chaque<br/>action terminée" --> HAND
  HAND -- "play_card" --> GONE([Jouée, puis défaussée])
```

- Le deck est **construit au hasard** au lancement du match : 20 tirages avec remise parmi
  toutes les cartes du contenu. Deux joueurs n'ont donc pas le même deck, et un deck peut
  contenir 20 fois la même carte. C'est la [[Hasard et déterminisme|seed]] qui en décide.
- La main de départ compte **2 cartes**. On pioche **une carte par action terminée**,
  donc au plus 6 pioches et 8 cartes vues par match.
- L'adversaire voit combien de cartes tu as en main et dans ton deck, **jamais lesquelles**.

## Les cartes actuelles

> [!note] Instantané du contenu
> Recopié depuis `content/source/cards.yaml` le 2026-11-13.

| Carte | Type | Cible | Condition | Effet |
|---|---|---|---|---|
| **Umami+** | globale | soi | aucune | umami +2 |
| **Sabotage** | contextuelle | adversaire | l'adversaire est en train de *Cuire* | acide +2 |

> [!warning] Sabotage ne sabote rien, pour l'instant
> Sabotage ajoute de l'acidité, et l'acidité n'est pas un critère de jugement : **la
> carte ne change pas le score**. C'est un problème d'équilibrage du contenu, pas un bug
> du moteur. Il disparaît dès qu'un critère pénalise `acide`.

## Peut-on jouer cette carte ?

Le parcours suivi par `GameCore._play_card` et `CardResolver.is_playable` :

```mermaid
flowchart TD
  S([play_card card_id]) --> H{La carte est<br/>dans ma main ?}
  H -- non --> R[intent_rejected]
  H -- oui --> T{Type de carte}
  T -- globale --> G{Phase planning<br/>ou exécution ?}
  G -- non --> R
  G -- oui --> OK
  T -- contextuelle --> X{Phase exécution ?}
  X -- non --> R
  X -- oui --> L{L'action EN COURS de la cible<br/>est l'action liée ?}
  L -- non --> R
  L -- oui --> OK["Effet appliqué à la cible<br/>carte retirée de la main"]
```

**La cible** est fixée par la carte, pas par le joueur : `self` désigne le lanceur,
`opponent` l'autre joueur. Le champ `target_player_id` de l'intention est accepté, puis
ignoré.

**Les effets** passent par `EffectResolver.apply` et sont de deux sortes :

- `{stats: {…}}` s'ajoute aux modificateurs permanents de la cible et compte
  immédiatement dans son plat (voir [[Stats et saveurs]]) ;
- `{rule: delay_execution_seconds, value: n}` gèle la timeline de la cible pendant n
  secondes. Aucune carte ne l'utilise encore ; seul l'événement *Coupure* s'en sert.

> [!tip] La fenêtre d'une carte contextuelle
> Sabotage n'est jouable que pendant les 45 s où l'adversaire cuit. Regarder sa
> timeline (qui est publique) indique à quel moment ouvrir le feu. Si l'adversaire
> ne prévoit aucune *Cuire*, la carte est une carte morte.

## Écarts

- [ecart:: Taille du deck] : [design:: 15 à 20 cartes] · [code:: toujours 20 (le max) ; le min de la config vaut 2 et n'est pas lu]
- [ecart:: Composition du deck] : [design:: « majorité contextuelle », ratio à chiffrer] · [code:: tirage uniforme avec remise parmi toutes les cartes, aucun ratio]
- [ecart:: Main de départ] : [design:: null, « à définir »] · [code:: 2 cartes]
