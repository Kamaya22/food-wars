---
type: mecanique
ordre: 8
resume: D'où vient le hasard, pourquoi il est rejouable, et ce que chaque joueur voit
phases: [planning, execution, judgment]
sources: [core/rng.gd, core/game_core.gd, core/systems/event_scheduler.gd]
aliases: [Hasard, Seed, Vision]
tags: [food-wars/mecanique]
---
# Hasard et déterminisme

## Une seule source de hasard

Tout l'aléatoire d'un match sort d'**un seul** générateur, initialisé avec la **seed**
que le relais tire au moment où la room se remplit. Son état (`rng_state`) fait partie de
l'état du jeu et voyage avec lui.

```mermaid
flowchart LR
  RL["Relais<br/>room_ready{seed}"] --> SEED((seed))
  SEED --> RNG["Rng seedé<br/>état sérialisé dans GameState"]
  RNG -- "au lancement" --> DK["Deck de chaque joueur<br/>(20 tirages, dans l'ordre des joueurs)"]
  RNG -- "à chaque événement" --> EV["Choix de l'événement<br/>parmi les candidats"]
```

**Il n'y a pas d'autre hasard.** Durées, effets, scores : tout le reste est
déterministe. Même seed et mêmes intentions aux mêmes ticks donnent exactement le même
match. Les tests rejouent des matchs entiers de cette façon, et c'est aussi ce qui
permettra un jour de faire tourner le jeu sur un serveur sans en changer les règles.

> [!note] Avec le contenu actuel, un seul événement existe
> Le tirage d'événement choisit donc toujours la *Coupure*. Le hasard ne joue réellement
> que sur la composition des decks.

## Qui décide, et qui voit quoi

L'**hôte** détient le seul état de jeu qui fait foi. L'invité envoie des intentions et
reçoit des *vues* filtrées (`GameCore.get_view`).

| Information | Moi | Mon adversaire |
|---|:-:|:-:|
| Ingrédients posés | ✅ | ✅ |
| Timeline et action en cours | ✅ | ✅ |
| **Stats du plat, en direct** | ✅ | ✅ |
| Prêt / pas prêt | ✅ | ✅ |
| Budget restant | ✅ | ❌ |
| **Cartes en main** | ✅ | ❌ (seulement le nombre) |
| Contenu du deck | ❌ (seulement le nombre) | ❌ (seulement le nombre) |
| Progression dans l'action en cours | ✅ | ❌ |

> [!tip] Un jeu à information presque complète
> Le plat de l'adversaire n'a rien de secret : on voit son score potentiel monter en
> direct. Le seul vrai bluff porte sur la main, et c'est ce qui donne leur intérêt aux
> cartes contextuelles. L'adversaire sait que tu peux le saboter ; il ne sait pas si tu
> as la carte.

La main de l'adversaire ne quitte jamais la machine de l'hôte : c'est le filtrage
anti-triche décrit dans la [[2026-07-19-food-wars-architecture-design|spec d'architecture]].
