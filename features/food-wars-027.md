---
id: food-wars-027
title: Le message « Action refusée » de l'écran de planning n'est jamais effacé
type: bug
status: done
priority: low
tags: [presentation, planning, godot]
project: food-wars
milestone: M5
created: '2026-08-02'
updated: '2026-12-15'
due: null
depends_on: [food-wars-022]
---

# Bug report

## Environment
- OS / platform : Windows 11, Godot 4.5.1 headless
- Runtime & versions : GDScript, GUT 9.5.0
- App version / commit : `394494e` (T6 du plan 4), branche `master`
- Fichier concerné : `presentation/scenes/planning_screen.gd` (`_rejection`, `_on_events_received`, `refresh`)

## Bug detected
- **Observed :** dès qu'une Intention est refusée, `_rejection.text` est renseigné et
  n'est plus jamais remis à vide. Ni une action valide ultérieure, ni `refresh(view)`
  ne l'effacent : le label garde « Action refusée : ingrédient inconnu: inexistant »
  jusqu'à la fin de la phase de planification (l'écran n'est détruit qu'au changement
  de phase, par `match.gd::_swap_screen`).
- **Expected :** le message de refus est un retour ponctuel. Il devrait disparaître
  quand le joueur repart d'un état sain — au minimum à la première Intention acceptée
  suivante (le prochain `refresh` avec une signature de vue différente), ou après un
  court délai.
- **Severity / impact :** faible, cosmétique mais trompeur. Le joueur qui a corrigé son
  geste continue de lire un reproche périmé, et un second refus au motif identique est
  indiscernable du premier (aucun changement à l'écran).

## Reproduction steps
1. Lancer une partie locale : `MatchSession.boot(MatchContent.db())` puis
   `MatchSession.start_local(1.0, 1234)`.
2. Instancier `PlanningScreen`, l'ajouter à l'arbre, puis `refresh(MatchSession.view())`.
3. Provoquer un refus :
   `MatchSession.submit(PlanningPresenter.add_ingredient("inexistant"))`
   → `_rejection.text == "Action refusée : ingrédient inconnu: inexistant"`.
4. Faire une action valide :
   `MatchSession.submit(PlanningPresenter.add_ingredient("tomate"))` puis
   `refresh(MatchSession.view())`.
5. Relire `_rejection.text` : le message de refus est **inchangé**. Idem après un
   `remove_ingredient(0)` suivi d'un `refresh`.

(Vérifié headless sous GUT pendant l'IVVQ de `food-wars-022` ; le trajet du refus
lui-même est couvert par `tests/test_planning_screen.gd`, critère 5.)

## Suspected causes
- Hypothèse 1 — `presentation/scenes/planning_screen.gd::_on_events_received` est le
  **seul** endroit qui écrit dans `_rejection` : il pose le texte et ne prévoit aucun
  chemin de retour à l'état vide.
- Hypothèse 2 — `refresh(view)` ne touche pas `_rejection` (par conception : le refus
  n'est pas dans la vue). Il manque un effacement explicite quand la signature de vue
  change, c'est-à-dire quand l'état a effectivement avancé.
- Hypothèse 3 — un refus est un événement horodaté sans durée de vie : ni le cœur
  (`GameCore._reject`) ni `MatchSession` ne diffusent d'événement « tout va bien »,
  donc l'écran n'a aucun signal d'extinction à écouter. Une péremption locale (Timer,
  ou effacement au prochain `refresh` utile) est à trancher côté présentation.

## Acceptance criteria
- [x] Bug no longer reproduces via the steps above
- [x] A regression test covering this case is added and passes
- [x] No new regressions in related tests


## Aggravant relevé en revue de `food-wars-022`

`NetSession._broadcast` n'adresse personne : les événements partent aux **deux** pairs.
Un `intent_rejected` provoqué par un joueur s'affiche donc aussi chez l'adversaire.
C'est assumé au §8 de la spec de présentation, et ce ticket ne demande pas de le
corriger.

Mais combiné au défaut ci-dessus, l'effet est nettement pire que chacun pris
séparément : le joueur innocent reçoit un « Action refusée : … » qu'il n'a pas causé,
et **rien ne l'efface** — il le garde à l'écran toute la phase de planification, sans
moyen de le chasser. C'est une raison de plus de trancher pour une péremption locale
(effacement au prochain `refresh` utile ou minuterie) plutôt que d'attendre un
adressage par destinataire dans `Protocol`.


## Correction (2026-12-15)

**Cause racine.** `PlanningScreen._on_events_received` était le seul écrivain de
`_rejection` et ne prévoyait aucun retour à vide ; `refresh(view)` ignorait le label
(hypothèses 1 et 2 confirmées). Le cœur ne diffusant aucun signal « tout va bien »
(hypothèse 3), la péremption devait être décidée côté présentation.

**Comportement retenu (sans minuterie).**
- Le message s'efface au premier `refresh` dont la `ViewSignature` diffère de celle
  relevée **au moment du refus** (lue dans `MatchSession.view()`, pas dans
  `_last_signature`) : l'état a réellement avancé. Un `refresh` qui ne change que le
  minuteur le laisse. Une action valide encore non redessinée (même frame) n'efface
  pas un refus qui lui est postérieur. Chez l'invité, les événements précèdent le
  snapshot du même tick : `view()` est bien l'état sur lequel le refus a été prononcé.
- Un second refus au même motif alors que le premier est encore affiché ajoute un
  compteur : « Action refusée : … (×2) », « (×3) »… Un motif différent remplace le
  message et remet le compteur à 1. Après effacement, le refus réapparaît sans compteur.
- Aggravant (refus de l'adversaire diffusé aux deux pairs) : le message reçu à tort
  disparaît désormais au premier changement d'état ; l'adressage par destinataire
  reste hors périmètre.

**Fichiers.** `presentation/scenes/planning_screen.gd` (`_show_rejection`,
`_clear_rejection`, effacement en tête de `refresh`, avant le court-circuit de
signature).

**Écran d'exécution.** Non concerné : il n'affiche pas les `intent_rejected`
(`ExecutionPresenter.event_lines` ne retient que `event_fired`, journal cumulatif
voulu). L'écran de jugement n'en affiche pas non plus. Aucun changement.

**Tests.** `tests/test_food_wars_027_refus_efface.gd` (7 tests) : étapes de repro
(action valide puis `refresh`, retrait puis `refresh`), refus conservé quand seul le
minuteur bouge, refus postérieur à une action valide de la même frame conservé,
réapparition après effacement, compteur (×2)/(×3) sur refus identiques consécutifs,
changement de motif. 5 des 7 échouent sans la correction. Suite complète :
Scripts 49, 401 tests, 398 réussis, 0 échec, 3 en attente.

## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- Trou de revue comblé : trajet réseau de l'invité (`tests/test_verification_lot_2026_12_15_integration.gd`). Refus revenu de l'hôte par le fil, conservé tant que l'état ne bouge pas, effacé après une action valide faite par un vrai clic sur le catalogue.
- Aggravant (refus diffusé aux deux pairs) : l'hôte innocent affiche le refus de l'invité, puis en est délivré dès que l'invité joue un coup valide.
- Mutation (effacement retiré de `refresh`) : 2 tests d'intégration tombent.

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
