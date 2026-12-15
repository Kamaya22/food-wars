---
id: food-wars-026
title: "Code de room sensible à la casse : saisi en minuscules, il est refusé"
type: bug
status: done
priority: medium
tags: [presentation, lobby, relais, ergonomie]
project: food-wars
milestone: M5
created: 2026-08-02
updated: '2026-12-15'
due: null
depends_on: [food-wars-021]
---

## Context

Relevé en revue de code de `food-wars-021`.

`relay/relay.js` génère les codes de room depuis un alphabet **exclusivement en
majuscules**, et la jointure se fait par un `Map.get(code)` exact. Côté client,
`lobby.gd::_on_join_pressed` ne fait que `strip_edges()` sur la saisie.

Conséquence : un joueur à qui l'on dicte son code et qui le tape en minuscules
reçoit `unknown_code`. L'erreur est correctement affichée — le critère
d'acceptation de 021 tient — mais le refus est gratuit : le code *est* le bon.

C'est le genre de friction qui se paie cher à l'usage, un code de room se
transmettant surtout à l'oral.

## Acceptance criteria

- [x] La saisie est normalisée en majuscules avant l'envoi au relais
      (`strip_edges()` puis `to_upper()`)
- [x] Un code saisi en minuscules rejoint la partie
- [x] Un code réellement inexistant continue d'afficher `unknown_code`
- [x] `tests/test_lobby_scene.gd::test_critere3_le_code_saisi_est_envoye_au_relais_dans_la_trame_join`
      est mis à jour : il fige aujourd'hui `"wok7"` comme contenu attendu de la
      trame, ce que la correction rend faux par construction

## Notes

Correction à un appel près. Le seul piège est le test ci-dessus, qui échouera —
c'est voulu, il documentait le comportement que ce ticket change.

## Correction (2026-12-15)

**Cause racine.** `lobby.gd::_on_join_pressed` transmettait la saisie après le
seul `strip_edges()`, alors que le relais génère ses codes en majuscules et les
retrouve par `Map.get(code)` exact : `wok7` ne désignait aucune room.

**Correctif.**
- `presentation/scenes/lobby.gd` : la saisie est envoyée en
  `strip_edges().to_upper()`.
- `relay/relay.js` (défense en profondeur) : `_control` normalise le code de
  `join` en `trim().toUpperCase()`. Coût d'une ligne, sans ambiguïté possible
  (l'alphabet des codes est exclusivement en majuscules), et tout client — pas
  seulement le lobby Godot, par exemple `scripts/net_smoke.gd` ou un futur
  client — bénéficie de la même tolérance.

**Tests de régression.**
- `tests/test_lobby_scene.gd::test_critere3_le_code_saisi_est_envoye_au_relais_dans_la_trame_join`
  attend désormais `"WOK7"` pour la saisie `"  wok7  "`.
- `tests/test_food_wars_026_code_casse.gd` (nouveau) : un code en minuscules
  part en majuscules et rejoint la partie sur `room_ready` ; un code inexistant
  saisi en minuscules affiche toujours `unknown_code`. Fichier dédié plutôt
  qu'ajout dans `test_lobby_scene.gd`, dont le nombre de tests est figé par le
  garde de `test_presentation_plan4_contract.gd`.
- `relay/relay.test.js` : `join` accepte ` wok0 ` ; `zzzz` renvoie toujours
  `unknown_code`.

Suites : Godot 378 tests, 375 verts, 0 échec, 3 en attente ; relais 11/11.

## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Revue (2026-12-15)

Verdict : **done**. Seule barrière avant fusion (IVVQ regroupée en fin de lot).

Critères :
- Normalisation `strip_edges().to_upper()` avant envoi — OK (`presentation/scenes/lobby.gd:99`).
- Code en minuscules rejoint la partie — OK (trame `WOK7` + `room_ready` côté lobby ; relais : ` wok0 ` reçoit `room_ready`).
- Code inexistant → `unknown_code` — OK (lobby et relais).
- `test_critere3_le_code_saisi_est_envoye_au_relais_dans_la_trame_join` attend `"WOK7"` — OK.

Contrôles :
- Suites relancées : Godot 378 / 375 verts / 0 échec / 3 en attente ; relais 11/11.
- Mutation (correctif retiré des deux côtés) : 3 tests Godot et 1 test relais tombent — les tests mordent.
- Chemins de jointure : lobby normalisé ; `scripts/net_smoke.gd` et la reprise d'un invité passent par `Relay._join`, couverts par la normalisation du relais.
- Alphabet `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` : majuscules ASCII et chiffres, `toUpperCase()` y est l'identité — aucune confusion possible entre deux codes générés.
- Pureté du relais : normalisation d'un champ du protocole, aucune règle de jeu.
- Placement : ajouter des tests à `test_lobby_scene.gd` (fichier de vérification compté par `test_presentation_plan4_contract.gd`) imposait de réaligner le plan — fichier séparé justifié.

Non bloquant : le test Godot « rejoint la partie » injecte `room_ready` au lieu de passer par un vrai relais ; `toUpperCase()` Unicode accepte quelques équivalences exotiques (`ſ`→`S`) sans risque de collision.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- Partie réseau réelle (`tests/test_verification_lot_2026_12_15_integration.gd`) : le code saisi `  wok7 ` dans le VRAI lobby arrive au relais en `WOK7` et apparie hôte et invité. Le relais du banc (`tests/fixtures/pair_relay.gd`) cherche le code tel quel, sans normalisation : c'est donc bien la moitié lobby qui est prouvée.
- Smoke E2E réel (relais Node + deux processus `scripts/net_smoke.gd`) : codes `WQDS` puis `4WVR` donnés à l'invité en minuscules (`wqds`, `4wvr`) → appariement, match joué jusqu'à FINISHED, sorties 0. Moitié relais prouvée (net_smoke ne normalise pas). `zzzz` → `ERREUR RELAIS: unknown_code`.
- Mutation (`to_upper()` retiré du lobby) : le test d'intégration tombe (`unknown_code`).

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
