---
type: mecanique
ordre: 1
resume: Les quatre phases, leur durée, ce qui les fait basculer et ce qu'on a le droit d'y faire
phases: [planning, execution, judgment, finished]
sources: [core/systems/phase_machine.gd, core/game_core.gd, content/source/match_config.yaml]
aliases: [Phases, Déroulé]
tags: [food-wars/mecanique]
---
# Déroulé d'un match

Un match traverse quatre phases, toujours dans le même ordre. Les durées viennent de
`content/source/match_config.yaml`. Tout avance au rythme de `GameCore.tick(delta)`,
appelé à chaque frame par l'hôte.

```mermaid
stateDiagram-v2
  direction LR
  [*] --> PLANNING : start_match(seed)
  PLANNING --> EXECUTION : les deux prêts, ou 150 s écoulées
  EXECUTION --> JUDGMENT : 330 s écoulées
  JUDGMENT --> FINISHED : 60 s écoulées
  FINISHED --> [*]
  note right of EXECUTION
    La fin de la timeline ne termine pas la phase :
    on attend toujours la fin du chrono.
  end note
  note right of JUDGMENT
    Le verdict est calculé à l'entrée
    de la phase, pas à sa sortie.
  end note
```

| Phase | Durée | Ce qui se passe | Ce qui la termine |
|---|---|---|---|
| **PLANNING** | 150 s | [[Composer son plat\|composer le plat]], jouer des [[Cartes\|cartes globales]] | les deux joueurs prêts, ou le chrono |
| **EXECUTION** | 330 s | la [[Timeline et actions\|timeline]] s'exécute, on pioche, on joue des cartes, un [[Événements aléatoires\|événement]] peut tomber | le chrono, uniquement |
| **JUDGMENT** | 60 s | le [[Jugement et score\|verdict]] est affiché | le chrono |
| **FINISHED** | — | plus rien n'est accepté | — |

> [!tip] « Prêt » n'est pas un verrou
> Se déclarer prêt (`set_ready`) ne bloque rien : tant que l'adversaire ne l'est pas, on
> peut encore ajouter ou retirer des ingrédients et des actions, et même repasser à
> « pas prêt ». Le planning se termine à l'instant où **les deux** sont prêts.

## Ce qu'on a le droit de faire, et quand

Toute action d'un joueur est une *intention* (`core/intents.gd`) envoyée à l'hôte, qui
l'accepte ou la refuse avec un `intent_rejected` et une raison.

| Intention | Planning | Exécution | Jugement / Fini |
|---|:-:|:-:|:-:|
| `add_ingredient` / `remove_ingredient` | ✅ | ❌ | ❌ |
| `add_action` / `remove_action` | ✅ | ❌ | ❌ |
| `set_ready` | ✅ | ❌ | ❌ |
| `play_card`, carte **globale** | ✅ | ✅ | ❌ |
| `play_card`, carte **contextuelle** | ❌ | ✅ si l'action liée est en cours | ❌ |

## Le match complet sur une ligne de temps

Le cas où les deux joueurs utilisent tout le planning :

```mermaid
gantt
  title Un match, chronos par défaut (en secondes)
  dateFormat X
  axisFormat %M:%S
  section Phases
  Planning        : 0, 150s
  Exécution       : 150, 330s
  Jugement        : 480, 60s
  Fin             : milestone, 540, 0s
  section Événements
  Chrono d'événement (240 s, relancé à l'exécution) : 150, 240s
  Événement tiré  : milestone, 390, 0s
```

Un match dure donc au plus **9 minutes**, ce qui colle à l'objectif de 10 minutes du game
design (`target_session_length_min`).

## Écarts

- [ecart:: Durées de phase] : [design:: « à affiner », de 2 à 3 min de planning, de 5 à 6 min d'exécution, environ 1 min de jugement] · [code:: 150 / 330 / 60 s fixés dans match_config.yaml]
- [ecart:: Fin anticipée de l'exécution] : [design:: non précisé] · [code:: l'exécution dure toujours 330 s, même quand les deux timelines sont finies depuis longtemps]
