---
id: food-wars-030
title: "La vue sérialisée perd l'ordre des joueurs : la cible d'une carte n'est pas dérivable côté invité"
type: bug
status: done
priority: medium
tags: [reseau, presentation, coeur, serialisation]
project: food-wars
milestone: M5
created: 2026-08-02
updated: '2026-12-15'
due: null
depends_on: [food-wars-023]
---

## Context

Relevé en revue de `food-wars-023`, en instruisant une question posée au relecteur :
*l'hypothèse d'ordre sur laquelle repose `PlanningPresenter._target_of` survit-elle
au trajet réseau ?* Elle n'y survit pas.

`GameCore.get_view` construit `opponents` en parcourant `state.player_order`, et les
dictionnaires Godot conservent leur ordre d'insertion. Chez l'hôte, la première clé
de `opponents` est donc bien le premier joueur de la table.

Chez l'invité, la vue traverse `Protocol.serialize` / `deserialize`, c'est-à-dire
`JSON.stringify` / `JSON.parse`. **`JSON.parse` rend les clés triées
alphabétiquement.** Vérifié à l'exécution sur une table `["p0", "zz", "aa"]` :

| | ordre de `opponents` |
|---|---|
| chez l'hôte (`get_view`) | `["zz", "aa"]` |
| chez l'invité (après JSON) | `["aa", "zz"]` |

Conséquence : à partir de **trois joueurs**, la vue de l'invité ne contient plus
l'information nécessaire pour désigner la cible que `CardResolver.target_id`
choisira. Aucun choix fait dans `_target_of` ne peut être juste des deux côtés —
trier est juste chez l'invité et faux chez l'hôte, ne pas trier fait exactement
l'inverse. Les deux versions ont existé dans le dépôt, chacune corrigeant un côté et
cassant l'autre.

**Sans effet sur le jeu tel qu'il est livré** : les parties sont en 1v1
(`["local", "dummy"]` ou `["host", "guest"]`), et avec un adversaire unique tout
choix le désigne. Le verdict du presenter n'est de plus qu'un indice d'affichage —
l'hôte reste autoritaire et refuse une carte injouable. C'est donc un défaut de
robustesse, pas un défaut visible.

La portée dépasse la désignation de cible : **toute** logique de présentation qui
s'appuierait sur l'ordre des clés d'un dictionnaire de la vue est fausse côté
invité. `ExecutionPresenter.opponent_rows` et `JudgmentPresenter._opponent_dish`
suivent la même convention et ont le même angle mort.

## Acceptance criteria

- [x] La vue porte l'ordre des joueurs explicitement, sous une forme qui survit à
      JSON — un `Array` (l'ordre d'un `Array` est préservé, contrairement aux clés
      d'un `Dictionary`)
- [x] `PlanningPresenter._target_of` s'en sert et rend le même verdict que
      `CardResolver.target_id` chez l'hôte **comme** chez l'invité, à trois joueurs
- [x] `ExecutionPresenter.opponent_rows` et `JudgmentPresenter._opponent_dish`
      utilisent la même source d'ordre
- [x] `tests/test_card_playability_equivalence.gd::test_limite_connue_la_vue_serialisee_perd_l_ordre_des_joueurs`
      est **supprimé** : il documente la limite que ce ticket lève, et il échouera
      une fois la correction faite — c'est voulu

## Notes

La correction la moins chère est d'ajouter `player_order` au dictionnaire rendu par
`GameCore.get_view`. Ce n'est pas une information secrète : les deux joueurs savent
qui est à la table, et `_public_view` laisse déjà passer bien davantage.

**Mais cela modifie `core/`**, ce que la contrainte globale du plan 4 interdit. Le
plan est terminé quand ce ticket sera pris, donc la contrainte ne s'applique plus
telle quelle — mais la règle de fond, elle, tient toujours : la modification doit
rester du **transport de données**. Ajouter un champ à la vue ne fait pas connaître
le rendu au cœur ; ce serait le cas si l'on y ajoutait une notion d'écran, de
sélection ou de joueur « local ». À vérifier en revue.

Alternative si l'on refuse de toucher `core/` : reconstruire l'ordre côté réseau
dans `Reconciler`, à partir d'un champ ajouté au message de `Protocol` plutôt qu'à
la vue. Plus de pièces, mais `core/` reste intact.

## Ajout — relevé en revue de `food-wars-023`

**Les commentaires aussi, pas seulement le code.** Après le commit `de31030`, seul
`planning_presenter.gd` porte le bloc `LIMITE CONNUE`. Trois autres endroits
affirment encore l'invariant réfuté, sans renvoi ni nuance :

- `execution_presenter.gd:28` — « Ordre d'insertion = ordre de la table, celui que
  get_view a suivi. »
- `judgment_presenter.gd:7-11` — « on suit l'ordre d'insertion des dictionnaires, qui
  est celui de `player_order` […] Jamais de tri alphabétique »
- `judgment_presenter.gd:78-79` — « c'est l'adversaire assis en premier à la table »

Les trois sont faux chez l'invité. Un lecteur d'`execution_presenter.gd` croira
l'invariant garanti — c'est précisément le commentaire qui ment plus tard.

Note secondaire : `JudgmentPresenter.verdict_lines` lit `result.scores.keys()`, elles
aussi triées chez l'invité. Sans conséquence, le joueur local étant repoussé en tête
de toute façon — mais à traiter dans la même passe pour que la règle soit vraie
partout où elle est écrite.

## Correction (2026-12-15)

**Cause racine.** La présentation tirait l'ordre des joueurs de l'ordre des clés des
dictionnaires de la vue (`opponents`, `result.scores`). Cet ordre est celui de
`player_order` chez l'hôte, mais la vue de l'invité traverse `JSON.stringify` /
`JSON.parse`, qui rend les clés triées alphabétiquement. La vue ne portait l'ordre de
la table sous aucune autre forme : à trois joueurs, l'invité ne pouvait pas désigner
la même cible que `CardResolver.target_id`.

**Modification de `core/` — transport de données uniquement.** `GameCore.get_view`
ajoute une clé à la vue :

```gdscript
"player_order": state.player_order.duplicate(),
```

C'est la table entière, lecteur compris, copiée de l'état : aucune notion d'écran, de
sélection ni de joueur « local » n'entre dans le cœur, et rien n'y dépend de la
présentation. L'information est publique (les deux joueurs savent qui est à la
table). `get_view` n'a qu'une forme de retour, la clé y est donc toujours présente.
`net/` n'a pas changé : `Protocol` sérialise la vue telle quelle et `Reconciler`
la stocke sans la reconstruire ni la modifier — `player_order` (un `Array`) arrive
intact chez l'invité, ce que les nouveaux tests vérifient sur le trajet réel.

**Présentation.** Une seule source d'ordre, dans `PlanningPresenter` :
`in_table_order(view, ids)` range des ids selon `view.player_order` (les ids absents de
`player_order` suivent dans leur ordre d'origine ; sans `player_order`, l'ordre des
clés est conservé — repli pour une vue ancienne ou construite à la main), et
`opponent_ids(view)` l'applique aux clés de `opponents`. L'utilisent :
`PlanningPresenter._target_of`, `ExecutionPresenter.opponent_rows`,
`JudgmentPresenter._opponent_dish` et `JudgmentPresenter.verdict_lines`.
`ViewSignature` trie ses clés pour une empreinte stable et n'affiche rien : inchangé.

**Commentaires.** Bloc `LIMITE CONNUE` de `planning_presenter.gd` réécrit ; les
commentaires de `execution_presenter.gd` (opponent_rows), `judgment_presenter.gd`
(convention d'ordre en tête de fichier, `_opponent_dish`) et de
`test_card_playability_equivalence.gd` (correspondance `_target_of`) disent
désormais la règle réelle : l'ordre vient de `view.player_order`, jamais des clés.

**Fichiers.**
- `core/game_core.gd`
- `presentation/view_models/planning_presenter.gd`
- `presentation/view_models/execution_presenter.gd`
- `presentation/view_models/judgment_presenter.gd`
- `tests/test_food_wars_030_ordre_joueurs.gd` (nouveau, 9 tests)
- `tests/test_game_core_tick_view.gd` (+1 test)
- `tests/test_card_playability_equivalence.gd` (−1 test, commentaires)

**Tests.**
- `tests/test_food_wars_030_ordre_joueurs.gd` : table `["p0", "zz", "aa"]`, vue de
  l'hôte contre vue de l'invité passée par `Protocol.serialize`/`deserialize` puis
  `Reconciler`. Couvre : `player_order` survit au trajet ; verdict de cible identique
  au cœur des deux côtés (cible qui cuit, alphabet trompeur, lanceur non premier) ;
  ordre de `opponent_rows` ; plat adverse du jugement ; ordre de `verdict_lines` ;
  repli sans `player_order` ; id absent de `player_order` toujours affiché. 8 des 9
  échouaient avant la correction, pour la raison du ticket.
- `tests/test_game_core_tick_view.gd::test_view_porte_player_order_dans_l_ordre_de_la_table` :
  `get_view` porte la table entière dans l'ordre, pour chaque lecteur, en copie.
- Supprimé : `test_limite_connue_la_vue_serialisee_perd_l_ordre_des_joueurs`.
  (Il n'aurait pas échoué de lui-même : les clés de `opponents` restent triées par
  JSON, c'est la présentation qui ne s'en sert plus. Il est supprimé parce que sa
  conclusion — « la cible n'est pas dérivable de la vue de l'invité » — est fausse.)

**Contrat du plan 4.** `test_card_playability_equivalence.gd` n'est pas un fichier
de `VERIFICATION_TEST_FILES`, et `test_presentation_plan4_contract.gd` ne compte que
les tests écrits dans le document de plan, pas ceux du fichier réel : aucun
ajustement de contrat ni de chiffre du plan n'est nécessaire. Le plan, document
historique, montre toujours le test supprimé dans le code de T7.

**Suite.** 48 scripts (= `ls tests/test_*.gd | wc -l`), 394 tests, 391 réussis,
0 échec, 3 en attente (`content/compiled/` absent, comme sur master).

## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- `player_order` arrive en `Array` `["host", "guest"]` chez l'invité par le vrai fil, des deux côtés de l'UI (`tests/test_verification_lot_2026_12_15_integration.gd`).
- Table à trois (le relais n'apparie que deux joueurs) : hôte `zz` et invités `mm`, `aa` sur un transport en mémoire qui fait passer chaque message par `Protocol.serialize`/`deserialize`, à travers les vraies `NetSession`. Chez `aa` : clés de `opponents` triées `[mm, zz]`, mais `opponent_ids` et `opponent_rows` suivent la table `[zz, mm]`, et `card_playable` rend le verdict du cœur dans les deux sens.
- Mutation (`player_order` retiré de `get_view`) : les 3 tests d'intégration tombent.

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
