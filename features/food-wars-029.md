---
id: food-wars-029
title: Un événement aléatoire tiré en phase de PLANNING n'est annoncé sur aucun écran
type: bug
status: backlog
priority: low
tags: [presentation, events, planning]
project: food-wars
milestone: M5
created: '2026-08-02'
updated: '2026-08-02'
due: null
depends_on: [food-wars-023]
---

# Bug report

Relevé pendant la vérification de `food-wars-023`. **Hors périmètre du ticket** : le
critère « événements aléatoires annoncés à l'écran » y est servi par l'écran
d'exécution, qui fonctionne. Le trou est ailleurs — en phase de planification.

## Environment
- OS / platform : Windows 11, Godot 4.5.1 headless, GUT 9.5.0
- App version / commit : `5bdec38` (écrans d'exécution et de jugement)
- Contenu : `content/source/events.yaml` ne définit aujourd'hui qu'un seul événement,
  `coupure`, fenêtré sur `execution` — le défaut est donc latent avec le contenu livré,
  et se déclenche dès qu'un événement `trigger_window: planning` est ajouté.

## Bug detected
- **Observed :** `GameCore.tick` appelle `EventScheduler.tick` aussi en phase PLANNING
  (`core/game_core.gd`, branche `elif state.phase == GameState.Phase.PLANNING`). Un
  `event_fired` y est donc produit, ses effets sont appliqués à tous les joueurs via
  `EffectResolver`, et l'événement remonte jusqu'à `MatchSession.events_received` — mais
  personne ne l'affiche : `PlanningScreen._on_events_received`
  (`presentation/scenes/planning_screen.gd`) ne traite que `intent_rejected`, et la
  coquille `match.gd` n'écoute délibérément pas `events_received`. Le joueur voit son
  plat changer sans explication.
- **Expected :** un événement du hasard est annoncé quelle que soit la phase où le cœur
  le tire — l'écran de planning devrait avoir son journal, ou réutiliser
  `ExecutionPresenter.event_lines`, qui produit déjà la ligne « ⚡ … ».
- **Severity / impact :** faible aujourd'hui (aucun événement de fenêtre `planning` dans
  le contenu de production), moyen dès qu'on en ajoute un : effet de jeu invisible,
  impossible à distinguer d'un bug de calcul du plat côté joueur.

## Reproduction steps
1. Ajouter au contenu un événement fenêtré planning, p. ex.
   `{"id": "rumeur", "name": "Rumeur de couloir", "trigger_window": "planning", "effect": {"stats": {"umami": 1}}}`.
2. `GameCore.start_match(...)`, laisser la phase à PLANNING, poser `state.event_timer_left = 0.1`,
   puis `GameCore.tick(db, state, 1.0)`.
3. Constater que les événements rendus contiennent
   `{"type": "event_fired", "event_id": "rumeur", "description": "Rumeur de couloir"}`
   (vérifié : phase 0, événement produit), et qu'aucun widget de `PlanningScreen` ne
   change — seul `_dish` bougera au rafraîchissement suivant, sans motif affiché.

## Suspected causes
- Hypothèse 1 — `presentation/scenes/planning_screen.gd` : le gestionnaire
  `_on_events_received` filtre `intent_rejected` et sort (`return` dès le premier),
  aucun cas pour `event_fired`.
- Hypothèse 2 — Répartition décidée dans le plan 4 : le journal d'événements a été placé
  sur le seul écran d'exécution (T8), la planification n'ayant qu'un label de refus (T6).
  Le cœur, lui, tire des événements dans deux phases.
- Hypothèse 3 — Alternative de conception : faire porter le journal par la coquille
  `match.gd` pour qu'il survive au changement d'écran. Le plan l'a explicitement exclu
  (T9 : « le bandeau ne porte que l'état du lien réseau ») — à trancher, pas à supposer.

## Acceptance criteria
- [ ] Bug no longer reproduces via the steps above
- [ ] A regression test covering this case is added and passes
- [ ] No new regressions in related tests


## Cas voisin — relevé en revue de `food-wars-023`

Même famille, autre bout de la phase. Dans `MatchSession._process`, `host_tick` émet
`events_received` **avant** `view_updated`. Sur le tick qui fait basculer l'exécution
en jugement, un événement tiré est donc journalisé dans un `ExecutionScreen` que le
`view_updated` suivant détruit immédiatement : il est affiché zéro frame.

Le trou symétrique n'existe pas à l'entrée en exécution — `GameCore.tick` fait tourner
`EventScheduler` avant `PhaseMachine.advance_timers`, donc l'écran existe avant le
premier événement de sa phase.

À traiter avec ce ticket : les deux cas ont la même cause de fond, un événement n'a
pas de destinataire garanti au moment où il est émis.
