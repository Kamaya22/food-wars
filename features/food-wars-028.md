---
id: food-wars-028
title: "Accès non gardés dans PlanningPresenter : un id de contenu inconnu plante l'écran"
type: bug
status: done
priority: medium
tags: [presentation, planning, contenu, robustesse]
project: food-wars
milestone: M5
created: 2026-08-02
updated: '2026-12-15'
due: null
depends_on: [food-wars-022]
---

## Context

Relevé en revue de code de `food-wars-022`.

`PlanningPresenter` est incohérent avec lui-même sur la robustesse aux identifiants
de contenu inconnus :

- `hand_rows` garde explicitement — `if not db.cards.has(card_id): continue` ;
- `chosen_ingredients` et `timeline_rows` indexent directement `db.ingredients[ids[i]]`
  et `db.actions[ids[i]]`, sans `has()`.

Un identifiant présent dans la vue mais absent de la `ContentDB` locale fait donc
planter l'écran de planning, au lieu de dégrader l'affichage d'une ligne.

Le déclencheur réaliste est un désaccord de contenu entre l'hôte et l'invité : la vue
vient de l'hôte, la `ContentDB` est locale. Or `net/protocol.gd` n'a **aucun**
handshake de version ni de hash de contenu — rien n'empêche deux pairs de jouer avec
des contenus différents. La cause racine est donc antérieure à ce ticket ; seule
l'incohérence de garde est neuve, et c'est elle que ce ticket corrige.

Ce n'est pas la même chose que `food-wars-025` : là, la `ContentDB` est vide au
démarrage ; ici, elle est pleine mais désaccordée avec celle du pair.

## Acceptance criteria

- [x] `chosen_ingredients` et `timeline_rows` gardent leurs accès comme le fait déjà
      `hand_rows`, et l'écran survit à un id inconnu
- [x] Le comportement retenu sur id inconnu est explicite et testé — ignorer la ligne
      ou afficher un libellé de repli, mais pas planter
- [x] Un test encode le cas, en construisant une vue portant un id absent de la db

## Notes

Point voisin, à trancher dans le même passage plutôt qu'à ouvrir séparément :
`PlanningPresenter` lit les bornes de partie dans **sa** `db.match_config`, alors que
le cœur les lit dans `state.config`, le snapshot pris chez l'hôte au `start_match`.
Si les deux diffèrent, le client grise mal. La conséquence reste bénigne — l'hôte est
autoritaire et refuse de toute façon — et le choix a été assumé pour ne pas modifier
`core/`. L'alternative propre serait d'exposer `config` dans `get_view`, ce qui touche
`core/` et demande donc une décision, pas une correction silencieuse.

## Correction (2026-12-15)

**Cause racine.** `chosen_ingredients` et `timeline_rows` indexaient
`db.ingredients[id]` / `db.actions[id]` sans `has()`. Le même motif existait dans
`ExecutionPresenter` (`timeline_progress` et `_action_names`, qui sert
`opponent_rows`) : un id d'action inconnu plantait aussi l'écran d'exécution.
`JudgmentPresenter.score_breakdown` n'est pas concerné : il itère sur les clés de
`db.criteria` elle-même, jamais sur des ids venus de la vue.

**Comportement retenu sur id inconnu.** Il dépend de ce que l'écran renvoie :

- listes **positionnelles** (ingrédients choisis, timeline, progression
  d'exécution, timeline adverse) : **libellé de repli** `"<id> (inconnu)"`
  (`PlanningPresenter.unknown_label`), coût affiché à 0, champ `known: false`.
  La ligne n'est jamais sautée : `planning_screen.gd` passe la *position* de l'item
  cliqué à `remove_ingredient` / `remove_action`, et `exec_index` est une position
  dans la timeline. Sauter une ligne décalerait toutes les suivantes, et le joueur
  retirerait le mauvais créneau (ou verrait le curseur sur la mauvaise étape) ;
- **main** (`hand_rows`) : on **ignore** la carte, comme avant. L'écran renvoie un
  `card_id`, pas une position : sauter une carte ne fait viser aucune autre carte.
  Ce choix est désormais commenté dans le code.

Aucune action du joueur ne peut donc viser un autre créneau que celui affiché.

**Fichiers.** `presentation/view_models/planning_presenter.gd`,
`presentation/view_models/execution_presenter.gd`. `core/` n'est pas modifié.

**Tests.** `tests/test_food_wars_028_ids_inconnus.gd` (7 tests) : vues construites
à la main avec un id d'ingrédient et un id d'action absents de la db, pour
`chosen_ingredients`, `timeline_rows` (dont l'alignement position → index de
`remove_action`), `hand_rows` (carte ignorée), `timeline_progress` (curseur aligné)
et `opponent_rows` (repli à sa place). Avant correction : 5 échecs par erreur
runtime « Invalid access to property or key ». Après : suite complète 385 tests,
382 passent, 0 échec, 3 en attente (content.json non généré).

### Point ouvert : bornes de partie lues dans la db locale

`PlanningPresenter` lit `ingredients_per_player_max` et `timeline_actions_max` dans
`db.match_config` local, alors que le cœur applique `state.config` (snapshot de
l'hôte). Non corrigé ici, car la correction propre touche `core/`.

- **Option A : statu quo.** Aucun changement de `core/`. En cas de désaccord, le
  client grise mal un bouton, mais l'hôte reste autoritaire et refuse l'intention.
  Conséquence bénigne, mais silencieuse.
- **Option B : exposer `config` (ou seulement les bornes) dans
  `GameCore.get_view`.** Le client grise selon les règles réellement appliquées.
  Coût : la vue grossit, `ViewSignature` et les tests de vue sont à ajuster, et
  `core/` est modifié.

**Recommandation : option B, limitée aux deux bornes utiles**, idéalement avec le
futur handshake de version de contenu dans `net/protocol.gd`, qui traiterait aussi
la cause racine de ce ticket. Décision laissée à l'utilisateur.

## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Revue (2026-12-15)

Verdict : **done**. Seule barrière avant fusion (IVVQ regroupée en fin de lot).

Critères :
- `chosen_ingredients` et `timeline_rows` gardés par `has()` comme `hand_rows`, l'écran survit — OK
  (`presentation/view_models/planning_presenter.gd:50`, `:73`).
- Comportement explicite et testé (libellé de repli, ligne conservée ; main : carte ignorée) — OK.
- Test construisant une vue avec un id absent de la db — OK (`tests/test_food_wars_028_ids_inconnus.gd`).

Contrôles :
- Suite relancée : Scripts 47 (= `ls tests/test_*.gd`), 385 tests, 382 verts, 0 échec, 3 en attente.
- Mutation (presenters de master + `unknown_label` seul) : 5 tests sur 7 tombent sur
  « Invalid access to property or key » — les tests mordent.
- Invariant d'index : `planning_screen.gd:142-149` passe bien la position de l'ItemList à
  `remove_ingredient` / `remove_action`, et le cœur fait `remove_at(idx)`
  (`core/game_core.gd:106`, `:126`). `execution_screen.gd` n'émet aucune intention
  positionnelle (seulement `play_card(card_id)`), la ligne conservée y sert l'alignement du curseur.
- Budget : `budget_text` lit `budget_left` de la vue (calculé par l'hôte, `core/game_core.gd:97`,
  `:107`) ; le coût 0 d'un ingrédient inconnu n'entre dans aucun calcul client.
- Accès restants `db.<table>[...]` dans `presentation/` : tous indexés par des clés de la db
  elle-même (catalogues, `score_breakdown`) ou déjà gardés — aucun id venu de la vue non gardé.
- Dépendance `ExecutionPresenter` → `PlanningPresenter.unknown_label` : même couche, fonction
  statique pure ; `execution_screen.gd` appelle déjà `PlanningPresenter.hand_rows`. Acceptable.
- Hors périmètre : `features/food-wars-037.md` est un ticket de backlog documentaire, sans code.

Non bloquant :
- L'écran affiche « <id> (inconnu) (0) » dans le panier (`planning_screen.gd:112`) : le 0 n'est
  pas le vrai coût chez l'hôte. Sans effet sur le budget restant, mais « (?) » serait plus honnête ;
  le champ `known` n'est pas encore lu par l'écran.
- `unknown_label` et le repli font `String(id)` (`planning_presenter.gd:22`, `:51`, `:74`) :
  un id non chaîne (nombre) planterait encore (`String(42.0)` lève une erreur runtime).
  Hors du déclencheur du ticket (ids de contenu toujours chaînes), `str(id)` serait plus robuste.
- `test_retirer_le_creneau_apres_l_inconnu_vise_le_bon_index` est en partie tautologique
  (`remove_action(p)["index"] == p`) ; il ne passe pas par `planning_screen.gd`.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- Trou de revue comblé : contenu réellement désaccordé (l'hôte connaît `safran` et `flamber`, pas l'invité) dans une partie réseau (`tests/test_verification_lot_2026_12_15_integration.gd`). L'écran de l'invité survit, affiche `safran (inconnu)` à sa place, la ligne inconnue n'est pas sautée, et l'écran d'exécution survit à `flamber`.
- Chemin du clic, non tautologique : les clics sur les lignes AFFICHÉES « Sucre » (après l'inconnu) et « 2. Cuire » produisent des intentions dont l'index, lu sur le fil, désigne `sucre` et `cuire` dans l'état de l'hôte.
- Mutation (ligne inconnue sautée) : le test tombe.
- Hors critères, relevé à cette occasion : l'hôte refuse TOUT retrait venu de l'invité (« forme: index entier requis », l'index arrive en flottant après JSON). Défaut antérieur, indépendant des ids inconnus : **food-wars-039**.

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
