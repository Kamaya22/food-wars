---
id: food-wars-029
title: Un événement aléatoire tiré en phase de PLANNING n'est annoncé sur aucun écran
type: bug
status: done
priority: low
tags: [presentation, events, planning]
project: food-wars
milestone: M5
created: '2026-08-02'
updated: '2026-12-15'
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
- [x] Bug no longer reproduces via the steps above
- [x] A regression test covering this case is added and passes
- [x] No new regressions in related tests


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

## Correction (2026-12-15)

### Cause racine
Un événement n'avait pas de destinataire garanti au moment où il est émis :
- en PLANNING, `PlanningScreen._on_events_received` ne traitait que
  `intent_rejected` (hypothèse 1, issue de la répartition du plan 4, hypothèse 2) ;
- sur le tick qui change de phase, l'événement est émis **avant** la vue du même
  tick, des deux côtés de la couture (hôte : `NetSession._broadcast` émet
  `events_produced` puis `MatchSession._process` émet `view_updated` ; invité :
  trame `events` puis trame `snapshot`, toutes deux avant `view_updated`). Il est
  donc journalisé dans l'écran que la vue suivante détruit. Le cas existe aussi
  à la bascule PLANNING → EXÉCUTION dès qu'un événement fenêtré planning tombe
  sur le dernier tick.

### Mécanisme retenu : (a), la coquille relaie au nouvel écran
`match.gd` écoute `events_received`, garde les `event_fired` reçus depuis la
dernière vue, et, **seulement s'il vient de monter un écran**, les lui remet par
`show_events(events)` ; le tampon est vidé à chaque vue. Sans bascule, l'écran en
place les a déjà affichés. Seuls les `event_fired` sont relayés : rejouer un refus
d'Intention sur un nouvel écran serait faux. Le bandeau reste réservé à l'état du
lien réseau (T9) : la coquille n'affiche rien, elle aiguille.

Pourquoi pas (b) (émettre `view_updated` avant `events_received`) :
- côté hôte, les événements partent de façon synchrone dans `host_tick` et dans
  `submit` (hors `_process`) ; les réordonner impose un tampon dans `MatchSession`
  pour les deux rôles, et change un ordre documenté (`planning_screen.gd`,
  commentaire de `_show_rejection` : « chez l'invité, les événements précèdent le
  snapshot du même tick ») ;
- vérifié : 027 est bien indépendant de l'ordre — un refus ne change pas l'état,
  donc `ViewSignature.of(MatchSession.view())` vaut la même chose avant et après
  la vue du tick — mais (b) ne dispense pas de donner un journal à l'écran de
  jugement, ni d'en donner un à la planification. (b) coûte plus (couche session
  + deux rôles) pour le même résultat ; (a) tient en une dizaine de lignes dans
  la coquille, sans toucher `net/` ni `core/`.

L'écran de jugement reçoit un journal « Événements » : un événement tiré sur le
dernier tick d'exécution y est lisible, et c'est un fait qui a touché le plat jugé.
`core/` est inchangé : le cœur tire légitimement des événements dans les deux phases.

### Fichiers
- `presentation/scenes/match.gd` : tampon `_pending_events`, relais au nouvel écran.
- `presentation/scenes/planning_screen.gd` : journal « Événements » (`_events`),
  `show_events` ; le refus garde son label.
- `presentation/scenes/execution_screen.gd` : `show_events` extrait de
  `_on_events_received`.
- `presentation/scenes/judgment_screen.gd` : journal « Événements », abonnement à
  `events_received`, `show_events`.
- `presentation/view_models/execution_presenter.gd` : commentaire de
  `event_lines`, désormais partagé par les trois écrans (réutilisé tel quel,
  comme `ExecutionScreen` réutilise déjà `PlanningPresenter.hand_rows`).

### Tests
`tests/test_food_wars_029_evenements_annonces.gd` (8 tests, contenu de la fixture
augmenté localement d'un événement `rumeur` fenêtré planning) : tirage en planning
par le cœur ; annonce sur l'écran de planning côté hôte et côté invité (trames
réelles injectées dans `WebSocketTransport`), persistance à la frame suivante ;
refus non confondu avec un événement ; événement du tick EXÉCUTION → JUGEMENT
lisible sur l'écran de jugement (hôte et invité) ; événement du tick PLANNING →
EXÉCUTION lisible sur l'écran d'exécution ; pas de doublon aux frames suivantes.
Avant correction : 6 échecs sur 8. Après : suite complète 50 scripts, 409 tests,
406 passent, 0 échec, 3 en attente.

## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- Trou de revue comblé : l'ordre de diffusion n'est plus recopié à la main ; c'est la vraie `NetSession` de l'hôte qui diffuse sur de vrais sockets (`tests/test_verification_lot_2026_12_15_integration.gd`). Annonce en planning chez l'invité (une seule ligne, pas de doublon), reçue aussi par l'hôte ; événement du tick PLANNING → EXÉCUTION lisible sur l'écran d'exécution de l'invité ; annonce côté hôte (UI hôte).
- « Retour au menu » puis nouvelle partie : après une partie réseau terminée (relais perdu), « Retour au menu » → nouveau lobby → « Partie locale » ; l'ancienne coquille est détruite et l'événement n'est annoncé qu'une fois dans la nouvelle partie.
- Mutation (relais de la coquille vers le nouvel écran retiré) : le test tombe.

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
