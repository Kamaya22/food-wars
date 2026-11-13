---
id: food-wars-023
title: "Écran d'exécution + révélation du jugement"
type: feature
status: done
priority: high
tags: [presentation, execution, judgment, godot]
project: food-wars
milestone: M5
created: 2026-07-29
updated: 2026-08-02
due: null
depends_on: [food-wars-022]
---

## Context

Rendre lisibles la phase d'exécution (les actions se déroulent dans le temps,
les événements aléatoires tombent) puis le jugement : score par critère pondéré
et vainqueur.

## Acceptance criteria

- [x] Progression de la timeline visible pendant l'exécution
- [x] Événements aléatoires annoncés à l'écran
- [x] Les deux plats révélés en phase de jugement
- [x] Détail du score par critère + vainqueur
- [x] Retour au menu / rejouer depuis l'écran de fin

## À traiter ici — relevé en revue de `food-wars-022`

La tâche T7 du plan crée `tests/test_card_playability_equivalence.gd`, qui verrouille
la duplication délibérée de `CardResolver.is_playable` par
`PlanningPresenter.card_playable`. **Une divergence existe déjà** et ce test doit la
faire tomber :

- `PlanningPresenter._target_of` désigne l'adversaire par **ordre alphabétique**
  (`_sorted_ids(opponents)[0]`) ;
- `CardResolver.target_id` (`core/systems/card_resolver.gd:7`) le désigne par le
  **premier de `state.player_order`**.

Inoffensif aujourd'hui : les deux seuls chemins de création de partie sont
`["local", "dummy"]` et `["host", "guest"]`, donc un adversaire unique. L'écart casse
dès trois joueurs, et c'est exactement ce qu'un garde-fou d'équivalence doit
attraper — écrire le test de façon qu'il l'attrape, pas de façon qu'il l'entérine.

Second point, mineur : le commentaire d'en-tête de `card_playable`
(`presentation/view_models/planning_presenter.gd`) renvoie au fichier
`tests/test_card_playability_equivalence.gd`, qui n'existe pas encore. Si ce ticket
glissait, cette référence resterait un mensonge dans le code livré.

## Notes d'implémentation

Tâches T7 et T8 du plan 4. Commits `ba878a1` (presenters + équivalence) et
`5bdec38` (écrans). Suite à **251** verts.

**La divergence signalée plus haut est corrigée.** Le test d'équivalence a été
écrit pour la faire tomber, et il l'a fait dans les deux sens — faux négatif et
faux positif. Les sept cas prévus par le plan ne pouvaient pas la voir : à deux
joueurs un seul adversaire existe, donc tout choix le désigne. Il a fallu deux
cas à **trois** joueurs. `_target_of` prend désormais `opponents.keys()[0]` sans
tri, `get_view` construisant `opponents` dans l'ordre de `player_order`.

**Reste dû, hors de ma portée :** la vérification manuelle de T8 (`godot` sans
`--headless`, 9 points). Quatre d'entre eux sont le **seul** contrôle de quatre
critères — un presenter juste dont personne n'affiche le résultat laisse le
critère non satisfait. J'ai sondé les deux écrans sous GUT (timeline cochée,
`Sabotage` dé-grisée quand l'action liée tourne chez la cible, journal
`⚡ Coupure de courant`, `VICTOIRE` avec un détail de score sommant exactement au
score du cœur, aiguillage des quatre phases), mais le rendu lui-même et le
bouton « Retour au menu » n'ont jamais été exercés.

**Couplage à encoder** : `JudgmentScreen` lit `MatchSession.local_id()` ; avec un
id vide il annonce `DÉFAITE` au vainqueur sans rien signaler. Non atteignable en
jeu, mais aucun test ne le couvre.

## Vérification (2026-08-02)

**Les cinq critères sont couverts par des tests automatiques, tous verts.** Suite
complète : **279 verts** (251 + 28 tests d'écran ajoutés ici), zéro échec.

La moitié PRESENTER était déjà verrouillée par T7 (`test_execution_presenter.gd`,
`test_judgment_presenter.gd`, `test_card_playability_equivalence.gd`). La moitié
ÉCRAN — que T8 laissait à une checklist manuelle jamais déroulée, et qui était le
**seul** contrôle de quatre des cinq critères — est écrite ici, sur le modèle de
`tests/test_planning_screen.gd` (pilotage de l'autoload, `add_child_autofree`,
`item_activated.emit`, `leave()` entre les cas) :

- `tests/test_execution_screen.gd` (**13 tests**) — critères 1 et 2 ;
- `tests/test_judgment_screen.gd` (**15 tests**) — critères 3, 4 et 5.

| Critère | Contrôle exécutable | Verdict |
|---|---|---|
| 1. Progression de la timeline | `✔ / ▶ / …` rendus par l'écran, curseur avancé par le **temps réel du cœur** (`_process` → `host_tick`), ligne adverse avec son action courante entre crochets | PASS |
| 2. Événements annoncés | « ⚡ Coupure de courant » entre au journal par `events_received`, **sans aucun `refresh()`** ; empilement, survie aux rafraîchissements, et `card_played` / `intent_rejected` qui ne polluent pas | PASS |
| 3. Les deux plats révélés | six lignes, une par statistique, chacune avec les DEUX valeurs (`umami — moi 8 / adversaire 0`, `sucre — moi 0 / adversaire 6`) | PASS |
| 4. Détail du score + vainqueur | `gras (×0.5) — moi 1.5` / `umami (×1.5) — moi 12.0`, somme des points **lue dans les widgets** = score affiché = score du cœur (13.5) ; VICTOIRE / DÉFAITE / ÉGALITÉ ; verdict conservé en phase TERMINÉ | PASS |
| 5. Retour au menu / rejouer | bouton présent et branché sur `_on_back_pressed`, scène de lobby chargeable et instanciable, `leave()` remet la session à zéro, `start_local` derrière rend budget plein / panier vide / aucun verdict traîné | PASS (voir réserve) |

**Réserve, critère 5** : `get_tree().change_scene_to_file(LOBBY_SCENE)` n'est pas
exercé — sous `gut_cmdln` il remplacerait la scène courante du run de tests. Tout
ce qui l'entoure l'est, y compris la chargeabilité de la scène visée, si bien
qu'il ne reste que l'appel lui-même, identique à celui de `lobby.gd` déjà couvert
par `test_lobby_scene.gd`.

**Aiguillage de la coquille** (commit `5bdec38`) : les quatre phases sont
vérifiées, et le trajet complet phase → écran → widgets l'est aussi (bascule en
EXÉCUTION, puis JUGEMENT, puis TERMINÉ).

**Contrôle de mutation, parce que les 28 tests sont passés du premier coup** :
marqueur de progression figé → 3 échecs ; `events_received` débranché →
5 échecs ; plat adverse retiré de l'affichage, poids du critère retiré, bouton
« Retour au menu » débranché → 5 échecs. Les tests mordent bien sur le code qu'ils
prétendent couvrir.

**Couplage `local_id` — jugé, encodé, non bloquant.** La voie dégradée est
inatteignable : `MatchSession.leave()` remet `_session` **et** `_local_id` à zéro
d'un seul geste, `view()` rend `{}` sans session, et `match.gd` ignore les vues
vides — `refresh()` n'est donc jamais appelé avec un id vide. Deux tests le
figent : l'un caractérise le comportement dégradé tel qu'il est (`DÉFAITE`, plus
aucune ligne « Vous »), l'autre garde les deux verrous qui le rendent hors
d'atteinte. Si l'un des deux saute un jour, un test tombe.

**Comptes du plan recalés** : deux fichiers de vérification en plus, donc point de
départ 201 → **229** et cumuls **231 · 234 · 241 · 241 · 258 · 258 · 279 · 279 ·
279**. Les deux fichiers sont inscrits dans `VERIFICATION_TEST_FILES`
(`tests/test_presentation_plan4_contract.gd`), sans quoi le garde de totaux
tombait — comme prévu.

**Défaut hors périmètre → `food-wars-029`** : le cœur tire aussi des événements en
phase de PLANNING (`GameCore.tick` appelle `EventScheduler.tick` dans les deux
phases), et là personne ne les annonce — `PlanningScreen` ne traite que
`intent_rejected`, la coquille n'écoute pas `events_received`. Latent avec le
contenu livré (l'unique événement est fenêtré `execution`), reproduit à
l'exécution avec un événement fenêtré `planning`.
