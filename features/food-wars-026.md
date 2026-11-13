---
id: food-wars-026
title: "Code de room sensible à la casse : saisi en minuscules, il est refusé"
type: bug
status: backlog
priority: medium
tags: [presentation, lobby, relais, ergonomie]
project: food-wars
milestone: M5
created: 2026-08-02
updated: 2026-08-02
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

- [ ] La saisie est normalisée en majuscules avant l'envoi au relais
      (`strip_edges()` puis `to_upper()`)
- [ ] Un code saisi en minuscules rejoint la partie
- [ ] Un code réellement inexistant continue d'afficher `unknown_code`
- [ ] `tests/test_lobby_scene.gd::test_critere3_le_code_saisi_est_envoye_au_relais_dans_la_trame_join`
      est mis à jour : il fige aujourd'hui `"wok7"` comme contenu attendu de la
      trame, ce que la correction rend faux par construction

## Notes

Correction à un appel près. Le seul piège est le test ci-dessus, qui échouera —
c'est voulu, il documentait le comportement que ce ticket change.
