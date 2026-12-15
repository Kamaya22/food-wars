---
id: food-wars-032
title: 'assert_string_contains : cinq appels passent leur message explicatif dans le paramètre match_case'
type: bug
status: backlog
priority: low
tags: [tests, gut, outillage]
project: food-wars
milestone: M5
created: '2026-08-03'
updated: '2026-08-03'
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

- [ ] Les cinq sites passent par une assertion qui accepte réellement un message
- [ ] Le message s'affiche au rapport : vérifié en faisant échouer au moins un des
      cinq, avant de le remettre au vert
- [ ] Plus aucun `assert_string_contains` du dépôt ne reçoit autre chose qu'un
      booléen en troisième argument
- [ ] La suite reste à 325/325, et aucun compte du plan ne bouge

