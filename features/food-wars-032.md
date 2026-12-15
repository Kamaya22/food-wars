---
id: food-wars-032
title: 'assert_string_contains : cinq appels passent leur message explicatif dans le paramètre match_case'
type: bug
status: done
priority: low
tags: [tests, gut, outillage]
project: food-wars
milestone: M5
created: '2026-08-03'
updated: '2026-12-15'
due: null
depends_on: [food-wars-024]
---

## Context

Relevé en vérification de `food-wars-024`, sur le correctif `626d050`. Les deux
appels fautifs de `tests/test_presentation_plan4_contract.gd` ont été corrigés dans
la foulée par `6fa2c27` (ils étaient dans le diff bloqué). Cinq autres subsistent,
dans des fichiers appartenant à `023` et à la vérification de `024` : les élargir au
diff d'un ticket bloqué aurait été pire que de les rapporter ici.

`assert_string_contains` n'a **pas** de paramètre de message. Sa signature, dans
`addons/gut/test.gd:1847` :

```gdscript
func assert_string_contains(text, search, match_case=true):
```

Le troisième argument est `match_case`. Y passer une phrase explicative la fait
disparaître du rapport d'échec et impose à `match_case` une valeur fortuite.

## Environnement

- Godot 4.5.1 stable, headless, `gut_cmdln`, `res://tests`
- GUT 9.5.0
- Branche `verif/food-wars-024`, HEAD `6fa2c27`, suite à 325/325 verts

## Observé vs attendu

Sites concernés :

| Fichier | Ligne | Ticket d'origine |
|---|---|---|
| `tests/test_execution_screen.gd` | 166 | 023 |
| `tests/test_execution_screen.gd` | 168 | 023 |
| `tests/test_execution_screen.gd` | 284 | 023 |
| `tests/test_judgment_screen.gd` | 120 | 023 |
| `tests/test_food_wars_024_verification.gd` | 337 | revue de 024 |

Observé, à l'échec (relevé à l'exécution sur le site aujourd'hui corrigé, en mutant
le document que le test lit) :

```
... to contain 'Le chiffre 273 est lui-même sous garde',
match_case=le paragraphe du garde doit citer le même point de départ que la mesure
```

Attendu, et obtenu après conversion en `assert_true(... .contains(...), message)` :

```
[Failed]: les contraintes d'entrée du plan doivent citer le même point de départ (273)
```

**L'assertion elle-même reste juste.** Une `String` non vide est vraie en GDScript,
donc `match_case` reçoit `true`, qui est déjà la valeur par défaut : la casse reste
significative et le test discrimine correctement. Mesuré des deux côtés — avant
correction, la mutation du document faisait bien échouer le test, seul le message
manquait. Le défaut est donc de **diagnostic**, pas de comportement : le jour où
l'un de ces cinq tests tombera, il faudra relire le test pour comprendre ce qu'il
affirmait, au lieu de le lire dans le rapport.

Un piège s'y ajoute pour la suite : un message **vide** (`""`) passerait `false` à
`match_case` et rendrait silencieusement l'assertion insensible à la casse.

## Reproduction

```
grep -rn "assert_string_contains(" tests/
```

Tout appel à trois arguments dont le troisième n'est pas un booléen est fautif. Pour
observer la perte : faire échouer l'un d'eux (par exemple changer `"EXÉCUTION"` en
`"EXECUTION"` dans l'en-tête attendu de `tests/test_execution_screen.gd:284`) et lire
la ligne `match_case=` du rapport.

## Portée

Cinq lignes, mécaniques. Correction : remplacer par
`assert_true(<texte>.contains(<recherche>), <message>)`, comme `6fa2c27` l'a fait aux
deux sites de `tests/test_presentation_plan4_contract.gd`. Aucun compte de test ne
bouge, aucun code de production n'est touché.

À ne **pas** confondre avec les huit appels à deux arguments (`test_end_to_end_match.gd`,
`test_execution_presenter.gd`, `test_judgment_presenter.gd`, `test_judgment_screen.gd:194`),
qui sont corrects et n'ont rien à changer.

## Causes suspectées

1. **La plus probable** — la majorité des assertions GUT (`assert_eq`, `assert_true`,
   `assert_null`…) prennent un message en dernière position. `assert_string_contains`
   est l'exception, et rien à l'appel ne le signale : le code se lit juste, se
   comporte juste, et ne trahit son défaut qu'à l'échec — c'est-à-dire au pire
   moment.
2. Contagion par copie : le premier site fautif date de `023` ; les suivants ont
   repris la forme du voisin, y compris dans le fichier de vérification de `024`.
3. Aucun garde ne relit la forme des appels d'assertion, alors que le dépôt en a
   déjà pour la pureté de `core/` et pour la frontière de `presentation/`. Le
   contrôle existe donc comme habitude, pas comme test.

## Acceptance criteria

- [x] Les cinq sites passent par une assertion qui accepte réellement un message
      (ainsi que les trois sites apparus depuis, voir Correction)
- [x] Le message s'affiche au rapport : vérifié en faisant échouer au moins un des
      cinq, avant de le remettre au vert
- [x] Plus aucun `assert_string_contains` du dépôt ne reçoit autre chose qu'un
      booléen en troisième argument
- [x] La suite reste à 325/325, et aucun compte du plan ne bouge
      (la suite a grandi depuis : voir les chiffres ci-dessous ; aucun compte du
      plan ne bouge)

## Correction (2026-12-15)

Branche `fix/food-wars-032`, depuis `master` à `26f4d29`.

**Inventaire.** Les 28 appels à `assert_string_contains` de `tests/` ont été relus ;
aucun appel à `assert_string_starts_with` / `assert_string_ends_with`. Les autres
assertions GUT utilisées par la suite (`assert_eq`, `assert_ne`, `assert_true`,
`assert_false`, `assert_gt`, `assert_lt`, `assert_lte`, `assert_almost_eq`,
`assert_null`, `assert_not_null`, `assert_push_error`) prennent bien un message en
dernière position. Huit sites fautifs, et non cinq : trois sont apparus depuis
l'ouverture du ticket (`025`, `029`, et `test_lobby_scene.gd`).

| Site (ligne après correction) | Ligne avant | Origine |
|---|---|---|
| `tests/test_execution_screen.gd:166` | 166 | 023 |
| `tests/test_execution_screen.gd:168` | 168 | 023 |
| `tests/test_execution_screen.gd:285` | 284 | 023 |
| `tests/test_judgment_screen.gd:120` | 120 | 023 |
| `tests/test_food_wars_024_verification.gd:362` | 362 (337 au ticket) | revue de 024 |
| `tests/test_food_wars_025_contenu_absent.gd:70` | 70 | 025 |
| `tests/test_food_wars_029_evenements_annonces.gd:128` | 128 | 029 |
| `tests/test_lobby_scene.gd:120` | 120 | 025 (clone frais) |

**Casse.** Les huit messages étaient des phrases non vides : `match_case` valait
donc `true` partout, comme par défaut. La conversion en
`assert_true(<texte>.contains(<recherche>), "<message>, vu : %s" % <texte>)` garde
une comparaison sensible à la casse ; aucun site ne demandait l'insensibilité. Le
suffixe `vu : %s` rend au rapport le texte observé, que le message de GUT
(« Expected '…' to contain '…' ») affichait et que `assert_true` n'affiche pas.
Aucune recherche n'est vide et tous les textes sont des `String` : le cas « texte
ou recherche vide → échec » de GUT reste couvert (`"".contains("x")` est faux).

**Contrats.** `test_execution_screen.gd`, `test_judgment_screen.gd`,
`test_lobby_scene.gd` et `test_food_wars_024_verification.gd` figurent dans
`VERIFICATION_TEST_FILES` : seul le nombre de `func test_` y est compté, il ne bouge
pas. Le plan `2026-08-02-food-wars-plan4-couche-presentation.md` ne cite que des
appels à deux arguments (presenters), non touchés.

**Garde.** `tests/test_food_wars_032_garde_assertions.gd` relit statiquement
`res://tests/test_*.gd` (commentaires et chaînes ignorés, appels sur plusieurs
lignes suivis) et échoue si `assert_string_contains` / `starts_with` / `ends_with`
reçoit un littéral de chaîne (y compris vide, `&"…"`, `^"…"`) en troisième
argument, en citant `fichier:ligne`. Trois contre-épreuves : un fautif par
assertion est désigné à la bonne ligne ; un appel étalé à guillemets simples et un
message vide sont désignés ; les formes correctes (deux arguments, booléen,
commentaire, chaîne, autre fonction, `assert_true(….contains(…), …)`) passent.
Avant conversion, le garde échouait en listant exactement les huit sites ; après,
il passe.

**Message au rapport.** Mutation temporaire de
`tests/test_execution_screen.gd:285` (`"EXÉCUTION"` → `"EXECUTION"`), puis
retour :

```
[Failed]: l'en-tête suit la phase, vu : EXÉCUTION — 330 s
```

**Suite.** Godot 4.5.1 headless, `content/compiled/` absent : Scripts 52
(= `ls tests/test_*.gd`), 426 tests, 423 verts, 0 échec, 3 en attente
(avant : Scripts 51, 422 tests, 419 verts, 3 en attente). Aucun code de
production touché.

## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- Garde statique `test_food_wars_032_garde_assertions.gd` vert sur les 57 fichiers de tests, y compris les deux nouveaux de cette vérification (aucun `assert_string_contains` à trois arguments ; les messages passent par `assert_true(x.contains(y), "…, vu : %s" % x)`).
- Aucun compte du plan ne bouge : `test_presentation_plan4_contract.gd` vert (les nouveaux fichiers ne sont pas dans `VERIFICATION_TEST_FILES`).

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
