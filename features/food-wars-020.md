---
id: food-wars-020
title: "Design + plan de la couche présentation"
type: feature
status: done
priority: high
tags: [presentation, design, godot]
project: food-wars
milestone: M5
created: 2026-07-29
updated: 2026-08-02
due: null
depends_on: [food-wars-018]
---

## Context

Le cœur et le réseau sont terminés et testés, mais le dépôt ne contient **aucune
scène** (`.tscn`) : le jeu ne se joue pas encore à la main. Avant d'écrire des
scènes, il faut une spec puis un plan, comme pour les trois couches
précédentes — notamment la frontière : comment une scène lit le view-model du
`Reconciler` et émet des Intentions, sans que le cœur apprenne quoi que ce soit
du rendu.

## Acceptance criteria

- [x] Spec de design sous `docs/superpowers/specs/` (arbre de scènes, flux
      view-model → UI, UI → Intentions)
      → `docs/superpowers/specs/2026-08-02-food-wars-presentation-design.md`
- [x] Décision : autoload/`Node` de session côté présentation vs pilotage manuel
      → autoload `MatchSession` (§2 de la spec) : il survit au changement de
      scène lobby → match et porte la seule boucle de frame du projet
- [x] Plan d'implémentation task-par-task sous `docs/superpowers/plans/`
      → `docs/superpowers/plans/2026-08-02-food-wars-plan4-couche-presentation.md`
      (9 tâches, réparties sur les tickets 021 à 024)
- [x] Contrainte préservée : `core/` reste pur (aucun `Node`, aucun `get_tree()`)
      → `core/` n'est pas modifié ; `grep -rn "extends Node\|get_tree\|\.tscn" core/`
      ne renvoie rien, et le plan en fait un critère vérifié à la dernière tâche

## Vérification (2026-08-02)

Livrable documentaire : les quatre critères sont encodés dans
`tests/test_presentation_plan4_contract.gd` (21 tests, tous verts). Ce fichier
vérifie l'existence et le contenu réel des deux documents, la pureté de `core/`
par scan récursif, et — surtout — le **contrat que le plan prend sur le code
déjà livré** (`NetSession`, `InMemoryTransport`, `GameCore.get_view`, `Intents`,
`Stats.KEYS`, `MatchConfigRes`, `display_name`, `CardResolver.is_playable`,
disponibilité du nom `events_produced`). Suite complète : **150 tests verts**
(129 de référence + 21 de vérification), `core/` inchangé par `39841b1` et
`56dac41` (`git diff --stat 4f47419 HEAD -- core/` est vide).

Aucun symbole référencé par le plan n'est erroné. La vérification a relevé
**quatre divergences spec ↔ plan**, non bloquantes (aucune ne touchait un critère
d'acceptation). **Toutes corrigées avant revue** — voir la section suivante :

1. `join_room` : la spec §2 écrit `join_room(url, code)`, le plan T3
   `join_room(code, url)` — ordre des arguments inversé.
2. `budget_text` : la spec §6 montre `"Budget : 4 / 10"`, le plan implémente
   `"Budget restant : 10"`. La forme de la spec n'est pas dérivable de la seule
   vue avec la signature `budget_text(view)` (le budget total vit dans
   `db.match_config.ingredient_budget`).
3. Boucle de frame : la spec §2 appelle `_session.poll(delta)`, le plan T3
   `_transport.poll(d)`. **Le plan a raison** — en mode relais le transport doit
   être sondé avant que `_session` existe, sinon `room_ready` n'arrive jamais.
   C'est le snippet de la spec qui est à corriger.
4. Plan T7, note sous `JudgmentPresenter` : « l'ordre place bien le joueur local
   en premier » est faux hors des ids de test `p0`/`p1` — en mode local
   `"dummy" < "local"`, et en relais `"guest" < "host"`. Cosmétique (ordre des
   lignes de score), mais la justification écrite est inexacte.

Note d'environnement : `content/compiled/` est gitignoré. `content.json` est bien
présent en local et se charge sans erreur, mais un clone neuf n'en a pas — le
plan le prévoit (échec bruyant + `python scripts/build_content.py`).

## Corrections apportées suite à la vérification (2026-08-02)

Les quatre divergences sont résolues dans les deux documents ; la suite reste à
150 verts après correction.

1. **`join_room`** — la spec adopte la signature du plan,
   `join_room(code, url := DEFAULT_RELAY_URL)` : le code est saisi à chaque
   partie, l'URL du relais a un défaut.
2. **`budget_text`** — la spec adopte `"Budget restant : 4"`. La forme
   `"Budget : 4 / 10"` aurait exigé de passer `db` au presenter pour une valeur
   purement décorative ; la vue ne porte que `you.budget_left`.
3. **Boucle de frame** — le snippet de la spec §2 est remplacé par celui du plan
   (`_transport.poll(d)` avant le garde `_session == null`), avec le commentaire
   qui explique *pourquoi* : poller à travers la session ne démarrerait jamais
   une partie en relais, puisque `room_ready` arrive par le transport.
4. **Ordre des lignes de verdict** — plutôt que de corriger la seule note, le
   plan corrige le comportement : `verdict_lines` remonte explicitement
   `local_id` en tête après le tri, et T7 gagne un test
   (`test_le_joueur_local_est_toujours_en_premiere_ligne`) qui utilise les
   identifiants réels `dummy`/`local`, ceux que l'ordre alphabétique piégeait.

**Conséquence sur les totaux du plan** : le point de départ passe de 129 à 150
(les 21 tests de contrat), et T7 gagne un test. Les totaux inscrits dans le plan
sont mis à jour en conséquence (152, 155, 162, 178, 193) ; les deltas par tâche
restent exacts, sauf T7 qui passe de +14 à +15.

**Un piège désamorcé pour l'implémenteur** : le test de contrat
`test_events_produced_serait_bien_un_ajout_strictement_nouveau` affirme que le nom
`events_produced` est libre — ce que la tâche T2 rend faux par construction. T2
comporte maintenant une étape explicite qui inverse cette assertion au lieu de la
supprimer, pour que l'additivité reste vérifiée.

## Revue (2026-08-02) — bloqué

Les **quatre critères d'acceptation sont satisfaits** et le diff (`4f47419..HEAD`,
3 commits, 4 fichiers, +2592 lignes) ne contient **rien hors périmètre** : deux
documents, un fichier de test, un `.uid`. Aucun octet dans `core/` ni `net/`.
Vérifications refaites par échantillon sur le code livré (`NetSession`,
`ITransport`/`InMemoryTransport`/`WebSocketTransport`, `GameCore`, `PhaseMachine`,
`CardResolver`, `ContentLoader`, `MatchConfigRes`, `IngredientRes`, `Stats`,
`GameState`, `Reconciler`, fixture `ValidContent`) : **aucun symbole ni signature
erronés**, totaux de tests par tâche exacts (152 / 155 / 162 / 178 / 193), aucun
placeholder, cohérence des noms entre tâches OK, ajouts `net/` bien additifs.

### Bloquant 1 — la spec se contredit sur les `.tscn` (5ᵉ divergence spec ↔ plan)

Spec §5 : « **Seuls deux `.tscn` existent** » (`lobby`, `match`) ; les trois écrans
de phase sont des `Control` construits en GDScript — c'est ce que fait le plan
(`planning_screen.gd`, `execution_screen.gd`, `judgment_screen.gd`, aucun `.tscn`).
Mais la table de découpage **spec §10** dit :

- food-wars-022 → « `planning.tscn` branché dans la coquille »
- food-wars-023 → « `execution.tscn`, `judgment.tscn` »

Reliquat d'avant la décision « deux `.tscn` seulement ». L'implémenteur de 022/023
qui lit la table de périmètre créera des scènes que le même document interdit —
c'est-à-dire du hors-périmètre semé par le livrable. Corriger §10.

### Bloquant 2 — le plan ne couvre pas les critères d'acceptation de 022 et 023

Le plan **revendique** une correspondance (`T5–T6 → 022 · T7–T8 → 023`, plan §
« Correspondance tickets » et spec §10). Cette revendication est fausse sur quatre
critères :

| Ticket | Critère | Où il est dans le plan |
|---|---|---|
| 022 | « Intention refusée par l'hôte = retour visuel » | T9 (→ ticket **024**), pas T5/T6 |
| 023 | « Événements aléatoires annoncés à l'écran » | **nulle part** — `event_fired{event_id, description}` est produit par `EventScheduler` et devient visible côté hôte grâce à `events_produced` (T2), mais aucun écran ne l'affiche |
| 023 | « Les deux plats révélés » + « Détail du score par critère » | **nulle part** — `JudgmentPresenter.verdict_lines` ne rend que les totaux ; le détail est pourtant dérivable de `you.dish` / `opponents[].dish` + `db.criteria` (`id`, `weight`), sans toucher `core/` |
| 023 | « Retour au menu / rejouer depuis l'écran de fin » | T9 (→ ticket **024**) |

Deux issues possibles, au choix de la session principale : ajouter les tâches
manquantes (un `JudgmentPresenter.criterion_rows(db, view)` et un journal
d'événements dans la coquille) et redistribuer T9, **ou** amender les critères de
022/023. En l'état, un implémenteur qui déroule le plan livrera un 023 refusé en
revue.

### Non bloquant — à connaître avant 021–024

1. **`ViewSignature.of` ignore `dish` et `hand_count`.** Conséquence : quand
   l'adversaire joue une carte ou qu'un `event_fired` modifie les stats sans
   toucher ingrédients / timeline / main / `exec_index`, la ligne « Plat » et la
   ligne adversaire restent périmées à l'écran. Ajouter `dish` (et `hand_count`
   adverse) à la signature coûte deux lignes.
2. **Test d'équivalence de jouabilité : garde-fou réel mais partiel.** Les 7 cas
   couvrent bien les branches de phase, mais (a) `_target_of` n'est jamais exercé
   sur `CardRes.Target.SELF` — la fixture n'a pas de carte contextuelle ciblant
   soi-même ; (b) seul `ok` est comparé, jamais `error`, alors que `hand_rows`
   remonte `reason` en infobulle ; (c) `_target_of` prend le premier adversaire
   par ordre alphabétique là où `CardResolver.target_id` prend le premier de
   `player_order` — équivalent en 1v1 seulement, ce que rien n'écrit. Une boucle
   sur `db.cards × phases × états de cible`, comparant `ok` **et** `error`,
   rendrait la promesse « si la règle change, la suite le signale » exacte.
3. **Trois divergences spec ↔ plan mineures qui subsistent** : spec §2 annonce
   `match_started(role)` là où le plan émet `match_started(is_host: bool)` ;
   spec §6 écrit `config.ingredients_max` alors que le champ réel est
   `MatchConfigRes.ingredients_per_player_max` (`ingredients_max` est une clé du
   snapshot `state.config`, hors de portée de la présentation) ; spec §6 dit
   `timeline_progress` dérivé de `exec_index` **et `exec_elapsed`** alors que le
   plan n'utilise que `exec_index` — et s'il utilisait `exec_elapsed`,
   `ViewSignature` filtrerait justement ces rafraîchissements.
4. **Récapitulatif des tests désynchronisé** : la table finale du plan compte 5
   tests pour `test_judgment_presenter.gd` alors que le fichier écrit en T7 en
   contient 6 (correction n°4). Somme de la table = 192, alors que les étapes et
   le total annoncé disent 193 (correct).
5. **`leave()` ne ferme pas le socket** : il met `_transport` à `null` et compte
   sur le ramasse-miettes ; `WebSocketTransport` n'expose pas de `close()`. Sans
   conséquence pour le mode local, à surveiller pour le retour au lobby en relais
   (T9).
6. **Contenu manquant = plantage tardif** : si `content/compiled/content.json`
   est absent, `GameContent.load_db` rend une `ContentDB` vide avec
   `match_config == null` ; l'échec bruyant arrive au `push_error`, mais le clic
   « Partie locale » plantera ensuite dans `GameCore.start_match`. Un garde dans
   `start_local` (message à l'écran plutôt que crash) serait bienvenu en T3/T4.

## Levée du blocage (2026-08-02)

Les deux points bloquants sont corrigés dans les deux documents. Suite : 152 verts
(150 + les 2 de `GameContent`, déjà livrés au titre de 021).

**Bloquant 1 — contradiction sur les `.tscn`.** La table §10 de la spec assignait
`planning.tscn`, `execution.tscn` et `judgment.tscn` aux tickets 022/023, alors que
§5 du même document dit « seuls deux `.tscn` existent ». Reliquat d'avant la
décision. §10 est réécrite et affirme désormais explicitement l'absence de ces
trois fichiers, avec la raison (un écran construit en code se teste headless).

**Bloquant 2 — critères de 022/023 non couverts.** Corrigé en complétant le plan,
pas en amputant les critères : ils décrivent le jeu qu'on veut.

| Critère | Était | Est maintenant |
|---|---|---|
| 022 — Intention refusée = retour visuel | T9 (ticket 024) | T6, écran de planning |
| 023 — Événements aléatoires annoncés | nulle part | `ExecutionPresenter.event_lines` (T7) + écran d'exécution (T8) |
| 023 — Les deux plats révélés | nulle part | `JudgmentPresenter.dish_comparison` (T7) + T8 |
| 023 — Détail du score par critère | nulle part | `JudgmentPresenter.score_breakdown` (T7) + T8 |
| 023 — Retour au menu depuis l'écran de fin | T9 (ticket 024) | T8, bouton sur l'écran de jugement |

Aucune de ces additions ne touche `core/`. Le détail par critère refait terme à
terme la somme de `JudgmentEngine.score_dish` (`dish[c.id] × c.weight`) en lisant
`db.criteria` ; un test vérifie que ce détail somme bien au score du cœur, ce qui
transforme la duplication en contrainte vérifiée. Les rejets et les événements
étant des faits ponctuels absents de la vue, les écrans les captent via
`events_received` plutôt que dans `refresh`.

Le partage est explicite : la coquille n'écoute plus `events_received` — son
bandeau ne porte que l'état du **lien réseau**. Une règle de jeu refusée n'a pas à
clignoter dans un bandeau de panne.

**Corrections annexes issues de la revue :**

- `ViewSignature` ignorait `dish` et `hand_count` : après une carte jouée ou un
  `event_fired`, la ligne « Plat » et la ligne adverse restaient périmées à
  l'écran. Corrigé, plus un test qui mute `stat_modifiers` — le champ que touchent
  réellement cartes et événements, `dish` n'étant pas stocké mais dérivé.
- `dish_comparison` / `score_breakdown` ne prennent pas de `local_id` : la vue est
  déjà relative à son lecteur.
- Récapitulatif des tests recalé : **48 tests neufs**, cumuls
  152 · 155 · 162 · 162 · 179 · 179 · 198 · 198 · 198.

**Contrainte découverte en exécutant T1** (ticket 021), remontée dans les
contraintes globales du plan : GUT 9.5 fait échouer tout test déclenchant un
`push_error` non déclaré. Le plan annonçait l'inverse. La parade est
`assert_push_error()`, qui vaut mieux que la tolérance décrite : l'échec bruyant
devient une assertion.

Reste non traité, noté pour l'implémenteur et non bloquant : le test d'équivalence
de jouabilité n'exerce pas `CardRes.Target.SELF`, ne compare que `ok` sans `error`,
et `_target_of` diverge de `CardResolver.target_id` au-delà du 1v1.

## Revérification (2026-08-02) — les deux blocages sont levés

Suite complète : **169 verts** (152 + 17 tests de revérification ajoutés à
`tests/test_presentation_plan4_contract.gd`). `core/` et `net/` toujours intacts :
`git diff --stat 4f47419 HEAD -- core/ net/` est vide. Les quatre critères
d'acceptation restent couverts et verts.

**Blocage 1 — levé, et désormais gardé.** §10 de la spec n'assigne plus aucun
`.tscn` : la ligne 022 comme la ligne 023 en sont exemptes, et le document affirme
« Aucun `.tscn` au-delà des deux de 021 ». Trois tests le figent, dont
`test_blocage1_les_scenes_fantomes_ne_sont_citees_que_pour_etre_niees` : `planning.tscn`,
`execution.tscn` et `judgment.tscn` ne peuvent apparaître dans la spec ou le plan
que précédés d'une négation. Contrôle négatif effectué — en réinjectant l'ancienne
ligne §10, le test tombe avec le nom fautif et son contexte.

**Blocage 2 — levé, et désormais gardé.** Les cinq critères de 022/023 sont
réellement planifiés, pas seulement cités en table : un test par critère vérifie la
présence de la *signature de fonction* (`static func event_lines(events: Array)`,
`static func dish_comparison(view: Dictionary)`,
`static func score_breakdown(db: ContentDB, view: Dictionary)`) **dans la section
T7**, son affichage **dans T8**, le rejet d'Intention **dans T6 et plus dans T9**,
et le bouton « Retour au menu » sur `JudgmentScreen`.

**Cohérence du nouveau code du plan avec le cœur livré — vérifiée à l'exécution :**

- `score_breakdown` : l'algorithme écrit en T7 est rejoué à l'identique dans un test
  sur un plat non nul (`bœuf` + `tomate` → umami 8, gras 3) ; sa somme égale
  `JudgmentEngine.score_dish` (13.5 avec les pondérations 1.5 / 0.5). `db.criteria`
  est bien indexé par `c.id`, ce que le test affirme aussi.
- `event_lines` : `EventScheduler.tick` est réellement appelé, et la forme produite
  est bien `{type: "event_fired", event_id, description}` avec `description` non vide.
- `dish_comparison` : `you.dish` **et** `opponents[].dish` existent tous deux dans
  `GameCore.get_view` (`_self_view` et `_public_view` appellent `Dish.compute`), et
  les deux plats du test sont distincts.
- `ViewSignature` : `PlayerState` n'a effectivement **pas** de champ `dish`, seulement
  `stat_modifiers` — muter ce dernier change bien le plat rendu par la vue, de +5
  exactement (le clamp de `Dish.compute` à ±50 ne mord pas). La justification écrite
  dans le plan est exacte.
- Récapitulatif des tests : les huit lignes de la table sont confrontées au nombre de
  `func test_` réellement écrits dans les corps de tâches (2 · 3 · 7 · 6 · 11 · 7 · 4 · 8),
  les deltas somment aux 48 annoncés, et les neuf cumuls 152 · 155 · 162 · 162 · 179 ·
  179 · 198 · 198 · 198 se déduisent bien de 150 + deltas.

### Trois défauts trouvés dans le contenu ajouté, et corrigés

1. **`planning_screen.gd` (T6) ne compilait pas.** En insérant le retour visuel de
   rejet, `_ready()` et `_on_events_received()` ont été collés **au milieu de
   `_build()`** : tout ce qui suit (colonnes, plat, bouton « prêt ») se retrouvait
   dans `_on_events_received`, où la variable locale `root` n'existe pas. Un
   implémenteur recopiant le snippet aurait eu « Identifier "root" not declared ».
   Les deux fonctions sont déplacées après la fin de `_build()`.
2. **Le garde-fou de `score_breakdown` ne gardait rien.** Le `_judged()` du test de
   T7 partait d'un match neuf : sans ingrédients, toutes les stats valent 0, donc
   « somme du détail = score du cœur » se réduisait à `0 == 0` et aurait été vraie
   avec n'importe quelle pondération. `_judged()` donne maintenant deux plats non
   nuls et distincts, le test exige `total > 0`, et `test_dish_comparison` vérifie
   des valeurs précises des deux côtés au lieu de la seule présence des clés.
3. **Compte périmé** : T5 Step 4 annonçait « PASS (5 tests) » pour un fichier qui en
   contient 6.

Corrigé aussi, hors défaut : §2 de la spec décrivait encore l'ancien périmètre de
`ViewSignature` (sans `dish` ni `hand_count`) alors que le plan les y a ajoutés.

### Non bloquant, toujours ouvert

Les points 2, 3 et 5 de la revue précédente subsistent et restent assumés : le test
d'équivalence n'exerce pas `CardRes.Target.SELF` et ne compare pas `error` ;
`match_started(role)` (spec §2) vs `match_started(is_host: bool)` (plan) ;
`config.ingredients_max` (spec §6) vs `MatchConfigRes.ingredients_per_player_max` ;
`timeline_progress` annoncé sur `exec_elapsed` dans la spec mais dérivé du seul
`exec_index` dans le plan ; `leave()` ne ferme pas le socket.

## Revue n°2 (2026-08-02) — les deux blocages sont levés, deux nouveaux défauts

**Les deux blocages de la première revue sont réellement levés, pas maquillés.**

*Blocage 1* — §10 de la spec ne nomme plus aucun `.tscn` : les lignes 022 et 023 de
la table sont vérifiées propres, et §10 affirme « Aucun `.tscn` au-delà des deux de
021 » avec sa raison. Le garde-fou
`test_blocage1_les_scenes_fantomes_ne_sont_citees_que_pour_etre_niees` fonctionne
comme annoncé (fenêtre de 220 caractères en amont, exige une négation).

*Blocage 2* — les cinq critères de 022/023 sont servis par du code écrit, pas par
une ligne de table. Vérifié à la source :

- `event_lines` filtre `type == "event_fired"` et lit `description` : c'est
  exactement ce que produit `EventScheduler.tick` (`{type, event_id, description}`,
  `description = ev.display_name`). Le repli sur `event_id` est correct.
- `dish_comparison` lit `you.dish` et `opponents[].dish` : les deux existent bien
  (`GameCore._self_view` et `_public_view` appellent tous deux `Dish.compute`).
- `score_breakdown` : **arithmétique revérifiée terme à terme**, pas seulement la
  forme. `JudgmentEngine.score_dish` fait `Σ dish[c.id] × c.weight` sur un `Array` ;
  le presenter fait `Σ` sur `db.criteria.keys()` triées, avec `c.id` comme clé de
  plat — et `db.criteria` est bien indexé par `c.id` (`ContentLoader._load_list`).
  Sur la fixture : bœuf+tomate → umami 8, gras 3 ; critères umami ×1.5, gras ×0.5 ;
  8×1.5 + 3×0.5 = **13.5**, identique à `score_dish`. Les valeurs sont des `int`
  des deux côtés (`Stats.clamp_stats`), donc aucune dérive de conversion.
- T6 : le rejet est capté par `events_received` (un rejet est ponctuel, absent de
  la vue) et `intent_rejected` porte bien `reason` (`GameCore._reject`). Le
  `_build()` recollé est corrigé : `root` ne fuit plus hors de sa fonction.
- La coquille (T9) n'écoute plus `events_received` ; son bandeau est réseau seul.
- `ViewSignature` couvre `dish` et `hand_count` ; muter `stat_modifiers` change bien
  le plat, `PlayerState` n'ayant pas de champ `dish`.
- Frontière : aucun des nouveaux fichiers ne touche `GameCore` / `NetSession` /
  `Protocol` / `Reconciler` / un transport (une exception en commentaire, voir
  advisory 1). `core/` et `net/` intacts : `git diff --stat 4f47419 HEAD -- core/ net/`
  est vide.

### Bloquant 3 — le récapitulatif des tests est périmé de 17, et son garde-fou aussi

Le commit qui « recale » les totaux (`f169464`) a ajouté **17 tests au fichier de
contrat lui-même** sans mettre à jour le point de départ qui le compte. Résultat :
la base réelle n'est pas 150 mais **167** (129 de référence + **38** tests dans
`tests/test_presentation_plan4_contract.gd`, et non 21).

Ce n'est pas hypothétique : T1 est déjà exécutée (`5f1f629`) et la suite est à
**169**, alors que le plan annonce « Expected : 152 tests (150 + 2) ». Les **neuf**
points de contrôle du plan sont donc faux de 17 :

| Endroit | Annoncé | Réel |
|---|---|---|
| Contraintes globales (l. 18) | « les 150 tests existants » | 167 |
| T1 Step 5 (l. 132) | 152 | 169 |
| T2 Step 6 (l. 254) | 155 | 172 |
| T3 Step 5 (l. 512) | 162 | 179 |
| T4 Step 5 (l. 757) | 162 | 179 |
| T5 Step 9 (l. 1181) | 179 | 196 |
| T6 Step 3 (l. 1378) | 179 | 196 |
| T7/T8/T9 (l. 1791, 2023, 2104) | 198 | 215 |
| Récapitulatif (l. 2186-2191) | cumuls 152…198, « 21 tests » | 169…215, 38 tests |

Et le garde-fou est vide : `test_les_deltas_par_tache_somment_aux_cumuls_annonces`
code en dur `var running := 150   # 129 de référence + les 21 de ce fichier`
(l. 530 du fichier de contrat). Il est vert *parce qu'il répète l'erreur du
document* — exactement le motif « garde-fou qui ne garde rien » que cette même
passe IVVQ avait corrigé sur `score_breakdown`. Les **deltas** par tâche (2·3·7·0·17·0·19·0·0
= 48) sont, eux, exacts et confrontés aux corps de tâches.

Correctif : base 167, cumuls **169 · 172 · 179 · 179 · 196 · 196 · 215 · 215 · 215**,
« 21 tests » → 38, et `running := 167` dans le test de contrat.

### Bloquant 4 — les cinq critères ajoutés n'ont aucune étape de vérification

Le blocage 2 a été levé en **planifiant** les cinq critères ; il n'a pas été levé en
les rendant **vérifiables**. Les presenters sont couverts par GUT (8 + 4 tests), mais
la moitié écran — la seule qui rende le critère visible au joueur — n'est contrôlée
nulle part. Chacune des cinq chaînes n'apparaît qu'une fois dans tout le plan, dans
le snippet qui la crée :

| Élément | Occurrence unique | Vérification |
|---|---|---|
| « Action refusée : … » (022) | l. 1282 | aucune — T6 Step 4 a 7 points, aucun sur le bandeau de rejet |
| Journal « Événements » (023) | l. 1871 | aucune — T8 Step 5 ne le cite pas |
| « Les deux plats » (023) | l. 1953 | aucune |
| « Détail du score » (023) | l. 1961 | aucune |
| Bouton « Retour au menu » (023) | l. 1971 | aucune — la checklist A de T9 teste « Quitter la partie », le bouton de la coquille, pas celui-ci |

C'est incohérent avec la stratégie de test que le plan se donne lui-même (spec §9 :
« les `.tscn` ne gardent que du câblage, **vérifié par la checklist manuelle** »).
En l'état, un implémenteur peut finir T6 et T8 avec les cinq éléments cassés,
toutes les cases cochées et la suite verte — et 023 sera refusé en revue pour la
seconde fois, ce que la correction visait précisément à éviter.

Correctif : une ligne par élément dans T6 Step 4, T8 Step 5 et la section A de
`docs/MANUAL-E2E.md` (provoquer un rejet et voir le message ; voir une ligne
d'événement apparaître ; les deux colonnes de plats ; une ligne par critère dont la
somme égale le score affiché ; le bouton ramène au lobby).

### Advisory — pour les implémenteurs de 021 à 024, non bloquant

1. **Le commentaire d'en-tête d'`ExecutionPresenter` fait tomber le grep de
   frontière.** Il écrit « (`GameCore._public_view`) » (T7 Step 5), donc
   `grep -rln "GameCore\|NetSession\|Protocol\.\|Reconciler\|Transport" presentation/`
   remontera **deux** fichiers, alors que T9 Step 5 attend `match_session.gd` seul.
   Défaut antérieur, présent dès `56dac41`, manqué à la première revue. Reformuler
   le commentaire (« la vue publique d'un adversaire ») suffit ; ne pas conclure à
   une vraie violation de frontière.
2. **Le premier lot d'événements d'une phase peut être perdu.** Dans
   `MatchSession._process`, `host_tick` (donc `events_produced`) part **avant**
   `view_updated`, or c'est `view_updated` qui fait créer l'écran de la phase. Les
   événements de la frame qui bascule en EXÉCUTION arrivent donc avant l'existence
   de `ExecutionScreen`. Sans gravité (fenêtre d'une frame), à connaître si un
   événement semble manquer au journal.
3. **Spec §6 n'a pas suivi.** Les sections `ExecutionPresenter` et
   `JudgmentPresenter` de la spec ne citent toujours que `timeline_progress`,
   `opponent_rows` et `verdict_lines` ; les trois fonctions neuves ne sont décrites
   qu'en §10. Le plan fait foi.
4. Les points 2, 3 et 5 de la première revue restent ouverts et assumés (équivalence
   sans `Target.SELF` ni comparaison de `error` ; `match_started(role)` vs
   `(is_host: bool)` ; `config.ingredients_max` ; `timeline_progress` sur
   `exec_elapsed` ; `leave()` ne ferme pas le socket).
5. `add_child()` depuis `_init()` dans les trois écrans, et `set_anchors_preset`
   sur un enfant de conteneur (sans effet) : légal et sans conséquence en grey-box,
   noté pour éviter une chasse au fantôme.

## Levée du blocage n°2 (2026-08-02)

Suite : **170 verts**. Commit `0e93d6e`.

**B3 — référence de comptage périmée, et garde complice.** Le fichier de contrat
est passé de 21 à 39 tests au fil des vérifications ; le plan comptait toujours 150
en point de départ, et `test_les_deltas_par_tache_somment_aux_cumuls_annonces`
codait ce 150 en dur. Il était vert parce qu'il **répétait** l'erreur du document
au lieu de la détecter — le même motif que le garde vacide de `score_breakdown`
corrigé au tour précédent.

Corrigé sans reproduire la faute : le point de départ n'est plus écrit à la main
mais dérivé (`REFERENCE_TESTS` = 129, l'état figé des tickets 001-019, plus les
tests de ce fichier comptés à l'exécution), et le garde exige que le plan annonce
la même valeur que celle qu'on mesure. Il a immédiatement attrapé sa propre dérive
quand ce commit a ajouté un test de plus. Contrôle négatif effectué.
Nouveaux cumuls : **170 · 173 · 180 · 180 · 197 · 197 · 216 · 216 · 216**.

**B4 — cinq critères planifiés, aucun vérifié.** Chacune des cinq chaînes
d'interface n'apparaissait qu'une fois dans tout le plan : à l'endroit qui la crée.
Un implémenteur pouvait finir T6 et T8 avec les cinq éléments cassés, cases cochées
et suite verte. Ajouté : un point de checklist manuelle par élément (T6 étape 4,
T8 étape 5, section A de `MANUAL-E2E`), et un test qui exige que chaque chaîne
apparaisse **deux** fois — création et vérification. Contrôle négatif effectué :
retirer les mentions de checklist en gardant le snippet de création fait bien
échouer le test, en nommant l'élément fautif.

**Points consultatifs traités :** le commentaire d'en-tête d'`ExecutionPresenter`
nommait le type du moteur et aurait fait remonter ce fichier par le grep de
frontière de T9 (reformulé) ; la spec §6 décrit désormais `event_lines`,
`dish_comparison`, `score_breakdown` et l'ordre local-en-tête ; T4 n'annonce plus
un `USER ERROR` mais le `pending()` réellement observé si le contenu compilé manque.

**Restent ouverts et assumés**, reportés aux tickets 021-024 : le test d'équivalence
n'exerce pas `Target.SELF` ni ne compare `error` ; `match_started(role)` vs
`(is_host: bool)` ; `config.ingredients_max` ; `timeline_progress` sur `exec_elapsed`
dans la spec ; `leave()` ne ferme pas le socket ; la fenêtre d'une frame où un
événement arrive avant que l'écran d'exécution n'existe.

## Revérification (2026-08-02) — au fil de la vérification de food-wars-023

Les quatre critères restent encodés et verts dans
`tests/test_presentation_plan4_contract.gd` (`test_critere1_*` × 3,
`test_critere2_*` × 2, `test_critere3_*` × 4, `test_critere4_*` × 2), et `core/`
est toujours pur (le scan récursif ne trouve aucun `extends Node`, `get_tree` ni
`.tscn`). Suite complète : **279 verts**.

Deux gardes de ce fichier ont été mis à jour par la vérification de
`food-wars-023`, sans que rien de leur intention change : `VERIFICATION_TEST_FILES`
accueille `tests/test_execution_screen.gd` et `tests/test_judgment_screen.gd`, et
le plan annonce le nouveau point de départ (229) et ses cumuls — ce que le garde
de totaux exige, et a bien exigé.

## Revue n°3 (2026-08-02) — plan exécuté, confronté au code livré : done

Premier tour où les affirmations des deux documents sont **confrontables**, T1 à T8
ayant été livrées par 021/022/023 (tous `done`). Suite : **281 verts** (39 scripts,
894 asserts), sans `--import`, arbre de travail propre après coup.

**Les quatre critères sont satisfaits, et vérifiés autrement que par les gardes :**

1. Spec présente ; §5 décrit un arbre de scènes qui correspond **fichier pour
   fichier** à `presentation/` tel que livré (2 `.tscn`, 3 écrans en GDScript,
   4 view-models). Les deux canaux (§1) sont ceux du code.
2. Autoload : `project.godot` l. 10 porte bien `MatchSession="*res://presentation/match_session.gd"`,
   et `match_session.gd` est le seul `_process` du projet.
3. Plan task-par-task, **et il a tenu à l'exécution**. Les 11 blocs de code du plan
   ont été diffés contre les fichiers réels : 7 identiques au caractère près
   (`match_session.gd`, `view_signature.gd`, `lobby.gd`, les trois écrans,
   `game_content.gd`), 3 ne différant que par des commentaires, et 1 — le
   `_target_of` de T5 — divergeant **comme le plan l'ordonne** : T7 étape 2 annonce
   « ÉCHEC sur les deux derniers cas (7 verts / 2 rouges) » puis prescrit
   `opponents.keys()[0]` sans tri. Rouge-puis-vert intentionnel, pas une dérive.
4. `core/` pur : `grep -rn "extends Node\|get_tree\|\.tscn" core/` muet,
   `git diff --stat 4f47419 HEAD -- core/` vide. Frontière tenue :
   `grep -rln "GameCore\|NetSession\|Protocol\.\|Reconciler\|Transport" presentation/`
   ne remonte que `match_session.gd`. `net/` : +13 lignes, le seul `events_produced`.

**Comptage du garde revérifié à la main, exact.** `REFERENCE_TESTS := 129` est bien
l'effectif de `tests/` à `4f47419` (recompté commit par commit). Les cinq fichiers de
`VERIFICATION_TEST_FILES` totalisent 100 tests (39+16+17+13+15) : base 229, celle que
le plan annonce. Les huit deltas de tâche valent 2·3·7·6·11·11·4·8 = 52, et
229 + 52 = **281 = l'effectif réel**. Aucun fichier de test n'échappe à la
décomposition (39 fichiers = 27 de référence + 7 de tâche + 5 de vérification).

**Rien hors périmètre** : les six commits du ticket ne touchent que les deux
documents et le fichier de contrat. Les retouches ultérieures du plan et du garde
sont portées par les commits de 021/022/023.

### Deux points consultatifs anciens, tranchés

- **`CardRes.Target.SELF` non exercé — sur-ingénierie, on ferme.** La branche est
  **inatteignable avec le contenu livré** : `_target_of` n'est appelé que pour une
  carte CONTEXTUELLE (`card_playable` sort avant pour les globales), et ni la fixture
  ni `content/source/cards.yaml` n'en contiennent une ciblant soi-même. Elle est de
  surcroît vraie par construction — le presenter rend `you`, le cœur rend
  `state.players[caster_id]`, le même joueur. Ajouter une carte de fixture
  exprès reviendrait à tester du contenu qui n'existe pas ; le jour où une carte
  contextuelle/self est écrite, c'est ce jour-là que le cas doit naître.
- **`error` jamais comparé — pas un défaut, mais une ligne à prendre au passage.**
  Un écart de motif coûte une infobulle inexacte, jamais un grisé faux : `ok` seul
  pilote l'activation. Les quatre motifs sont aujourd'hui identiques au caractère
  près des deux côtés. `_assert_equivalent` peut comparer les deux en une ligne —
  à faire rouler avec `food-wars-030`, qui rouvre déjà ce fichier.

### Écarts documentaires relevés, aucun bloquant

Aucun ne touche un critère, aucun ne décrit un comportement faux du code, tous se
corrigent en une ligne. Notés pour une passe de toilettage, pas pour un blocage :

1. Spec §2, liste des signaux : `match_started(role)` ; le code émet
   `match_started(is_host: bool)` (`presentation/match_session.gd` l. 11), et
   `lobby.gd` s'y branche avec un `bool`.
2. Spec §6 : `config.ingredients_max` et « les bornes (`ingredients_max`,
   `timeline_max`) » ; les champs de `MatchConfigRes` sont
   `ingredients_per_player_max` / `timeline_actions_max`. Les noms cités sont réels
   mais appartiennent au **snapshot** `state.config` (`core/game_core.gd` l. 7-8),
   pas à l'objet que la phrase désigne — et la source (`db.match_config`) est,
   elle, correctement nommée.
3. Spec §2, table d'API : `is_host()`, `boot()`, `default_relay_url()` livrés et
   non listés ; `start_local` a gagné un `seed_value`.
4. Spec §6 : `JudgmentPresenter.outcome_text` livré, non décrit.
5. Spec §9 et « Décisions verrouillées » : « les `.tscn` ne gardent que du câblage,
   vérifié par la checklist manuelle » — 61 tests d'écran headless le vérifient
   désormais. Le document sous-estime sa propre couverture.
6. Plan : trois `ids.sort()` résiduels (`opponent_rows`, `verdict_lines`,
   `_opponent_dish`) que le code livré ne fait pas — c'est **le code qui a raison**,
   la convention d'ordre étant celle de `player_order`. Sans effet en 1v1, et
   sans effet du tout hors ordre d'affichage.

`timeline_progress` sur `exec_elapsed`, ouvert depuis la première revue, est en
revanche **résolu** : la spec §6 ne parle plus que d'`exec_index`, comme le code.

La vérification manuelle des écrans reste non exécutée (pas d'affichage) — reportée
à `food-wars-024`, non bloquante pour la troisième fois.
