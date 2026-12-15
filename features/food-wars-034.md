---
id: food-wars-034
title: 'Contenu présent mais inutilisable : diagnostic trompeur (« JSON invalide » pour un fichier illisible, « Contenu introuvable » pour un fichier présent)'
type: bug
status: done
priority: low
tags: [contenu, presentation, robustesse, diagnostic]
project: food-wars
milestone: M5
created: '2026-12-15'
updated: '2026-12-15'
due: null
depends_on: [food-wars-025]
---

## Context

Relevé en vérification de `food-wars-025` (HEAD `592af63`), sur les cas limites
« fichier présent mais corrompu / illisible / invalide ». Le correctif de `025`
fait ce qu'il doit : la partie est refusée proprement et un message arrive au
lobby. Mais le **texte** de ce message induit en erreur dans deux cas, alors que
le ticket demandait un état « diagnosticable » par un humain.

## Environnement

- Godot 4.5.1 stable, headless, Linux
- Branche `fix/food-wars-025`, HEAD `592af63`
- Tests : `tests/test_food_wars_025_verification.gd`
  (`test_F_fichier_present_mais_illisible`, `test_F_fichier_json_corrompu`,
  `test_F_contenu_valide_sans_match_config`, `test_F_match_config_present_mais_contenu_invalide`)

## Observé vs attendu

1. **Fichier présent mais illisible** (droits `000`) : `ContentLoader`
   (`content/content_loader.gd:9-21`) teste `file_exists`, puis
   `FileAccess.get_file_as_string()` rend `""` sans que l'échec d'ouverture soit
   examiné ; le parseur JSON échoue sur la chaîne vide. Observé :
   `JSON invalide dans : <chemin>`. Attendu : une raison qui dit que le fichier
   n'a pas pu être lu (droits, verrou…), pas qu'il est mal formé — relancer
   `build_content.py` ne réparera pas des droits.
2. **Fichier présent mais invalide** (JSON corrompu, `match_config` manquant,
   validation en échec) : le lobby (`presentation/scenes/lobby.gd`,
   `_show_content_state`) préfixe toujours par « Contenu introuvable : », d'où par
   exemple « Contenu introuvable : JSON invalide dans : … » ou « Contenu
   introuvable : ingredient 'tomate' : cost negatif (-3) — … ». Le contenu a été
   trouvé ; il est inutilisable. Attendu : un préfixe neutre (« Contenu
   injouable : ») ou distinct selon le cas.

La raison détaillée, elle, est exacte dans les cas 2 ; seul le préfixe trompe.

## Reproduction

1. Écrire un `content.json` valide, puis `chmod 000` dessus ; appeler
   `MatchSession.boot_from_file(<chemin>)` (ou lancer le jeu avec ce fichier à la
   place de `content/compiled/content.json`).
2. `content_problem()` vaut « JSON invalide dans : … — lancer `python
   scripts/build_content.py` ».
3. Ouvrir le lobby : « Contenu introuvable : JSON invalide dans : … ».

## Portée

Texte de diagnostic uniquement. Le refus de partie et la désactivation des boutons
sont corrects et couverts par les tests de vérification de `025` ; ils ne doivent
pas changer.

## Causes suspectées

1. `ContentLoader.load_from_json_file` ne consulte pas `FileAccess.get_open_error()`
   après `get_file_as_string()` : lecture ratée et contenu vide sont confondus.
2. Le libellé du lobby a été écrit pour le cas du ticket (clone frais, fichier
   absent) et appliqué tel quel à tous les échecs de chargement.
3. Aucun test ne figeait le texte pour les cas « présent mais inutilisable » avant
   la vérification de `025`.

## Acceptance criteria

- [x] Un fichier présent mais illisible donne une raison qui parle de lecture, pas
      de JSON
- [x] Le lobby n'écrit plus « introuvable » pour un fichier trouvé ; le cas du
      clone frais garde un message qui cite `python scripts/build_content.py`
- [x] Les tests de `tests/test_food_wars_025_verification.gd` et
      `tests/test_food_wars_025_contenu_absent.gd` restent verts (en ajustant les
      libellés attendus si besoin)

## Correction (2026-12-15)

Branche `fix/food-wars-034`, depuis `master` à `c77ec3d`. Portée tenue : seul le
texte change ; refus de partie et boutons grisés (025) intacts.

**Causes racines.**
1. `ContentLoader.load_from_json_file` lisait par `FileAccess.get_file_as_string()`,
   qui rend `""` sur une ouverture ratée : la chaîne vide partait au parseur et
   l'échec de lecture devenait « JSON invalide ».
2. Le lobby n'avait aucune donnée pour distinguer « absent » de « présent mais
   inutilisable » : il préfixait tout par « Contenu introuvable ».

**Correctif.** La nature de l'échec voyage en donnée, jamais en texte analysé ;
dépendances vers le bas (content → presentation).
- `content/content_loader.gd` : `enum Failure { NONE, MISSING, UNREADABLE, INVALID }`
  et `LoadResult.failure`. Le fichier est ouvert par `FileAccess.open` ; `null` →
  `UNREADABLE`, raison `lecture impossible : <chemin> (<error_string(get_open_error())>)`.
  JSON mal formé ou non-objet, `match_config` manquant/invalide, validation en
  échec → `INVALID`.
- `content/game_content.gd` : `BUILD_HINT`, `PERMISSIONS_HINT` et
  `remedy(failure)` ; le `push_error` console propose le bon remède.
- `presentation/match_session.gd` : retient `_load_failure` (rattaché à la db
  chargée, comme `_load_problem`) ; `content_problem()` choisit le remède ;
  nouveau `content_missing()` (fichier absent, ou db injectée sans chargement).
- `presentation/scenes/lobby.gd` : préfixe « Contenu introuvable » si
  `content_missing()`, sinon « Contenu injouable ».

**Libellés.**

| Cas | `content_problem()` | Label du lobby |
|---|---|---|
| Fichier absent | `fichier introuvable : <chemin> — lancer `python scripts/build_content.py`` | `Contenu introuvable : …` |
| Illisible (chmod 000) | `lecture impossible : <chemin> (Can't open file) — vérifier les droits de lecture du fichier` | `Contenu injouable : …` |
| JSON corrompu / fichier vide / non-objet | `JSON invalide dans : <chemin> — lancer …build_content.py` | `Contenu injouable : …` |
| `match_config` manquant | `match_config manquant — lancer …build_content.py` | `Contenu injouable : …` |
| Validation en échec | `ingredient 'tomate' : cost negatif (-3) — lancer …build_content.py` | `Contenu injouable : …` |
| ContentDB vide injectée / `boot(null)` | `aucune configuration de match (match_config) chargée — lancer …` | `Contenu introuvable : …` (inchangé) |

Le motif de `session_ended` (« contenu absent : … ») n'est pas modifié : hors du
périmètre décidé, il porte néanmoins désormais la bonne raison et le bon remède.

**Tests.**
- Nouveau `tests/test_food_wars_034_diagnostic.gd` (7 tests) : classement
  `Failure` du chargeur, puis pour chaque cas (absent, illisible — `pending` si le
  compte lit malgré `chmod 000` —, JSON corrompu, fichier vide, `match_config`
  manquant, validation en échec) le texte de `content_problem()` ET le label du
  lobby, boutons toujours grisés. Écrits avant le correctif : 6 échecs pour les
  raisons du ticket, le cas « absent » déjà vert (libellé inchangé).
- `tests/test_food_wars_025_verification.gd` : `test_F_fichier_present_mais_illisible`
  exigeait le conseil `build_content.py` ; il exige désormais « lecture
  impossible : <chemin> », l'absence de « JSON » et le conseil sur les droits
  (paramètre `hint` des aides `_assert_refused_once` / `_assert_human_readable`).
  Aucune fonction de test ajoutée ni retirée.

**Suite.** Scripts 53 (= `ls tests/test_*.gd`), 433 tests, 430 réussis,
0 échec, 3 en attente (les mêmes qu'avant). `content/compiled/` absent.

## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Revue (2026-12-15)

Verdict : **validé → done**. Revue de `git diff master...HEAD` (HEAD `df27c40`).

**Critères d'acceptation.**
- [x] Fichier illisible → `lecture impossible : <chemin> (Can't open file) — vérifier les droits de lecture du fichier`, sans « JSON » ni conseil de build (vérifié en réel, chmod 000, compte non root : le test n'est pas `pending`).
- [x] Lobby : « Contenu injouable » pour illisible / corrompu / vide / `match_config` manquant / validation en échec ; « Contenu introuvable » + `python scripts/build_content.py` conservé pour le fichier absent.
- [x] `test_food_wars_025_verification.gd` et `test_food_wars_025_contenu_absent.gd` verts.

**Points vérifiés.**
- Chaque chemin de `ContentLoader` pose `failure` : absent → MISSING, `open` nul → UNREADABLE, parse/non-objet → INVALID, `load_from_dict` → NONE ssi `ok`, sinon INVALID. Aucun `ok == false` avec NONE. Autres appelants (`tests/test_content_*.gd`, `test_presentation_plan4_contract.gd`, `fixtures/match_content.gd`, `test_food_wars_029`) n'utilisent que `ok/db/errors` : intacts.
- État périmé : `_load_failure_kind()` suit `_db == _loaded_db`, comme `_load_problem`. Sonde manuelle : JSON invalide → `boot(ContentDB.new())` → introuvable/build ; `boot(null)` → idem ; réinjection de la db chargée → « JSON invalide », non manquant ; session neuve → manquant. Cohérent.
- `content_missing()` vrai pour db vide injectée / `boot(null)` : sensé (rien n'a été trouvé ni chargé) et identique au comportement 025 figé par `test_food_wars_025_contenu_absent.gd:171`.
- Comportement 025 inchangé : refus, un seul `session_ended`, boutons grisés (couverts par 025 et par `_boot_and_open_lobby`).
- Test 025 `test_F_fichier_present_mais_illisible` renforcé : il exige désormais `lecture impossible : <chemin>`, l'absence de « JSON » et le conseil sur les droits ; les gardes « contenu absent : », un seul `session_ended`, aucune trace moteur restent. `hint` par défaut = `BUILD_HINT`, les autres appels inchangés.
- Suite : Scripts 53 (= `ls tests/test_*.gd`), 433 tests, 430 réussis, 0 échec, 3 en attente (contenu compilé absent).

**Non bloquant (suite à donner).**
- Le motif de `session_ended` commence toujours par « contenu absent : » pour tout échec (`presentation/match_session.gd:20,92`). Peu visible : le lobby grise les boutons dès que le contenu est injouable, ce motif n'atteint l'écran que par `_on_room_ready` ou un appel programmatique. À traiter dans un ticket séparé (renommer le motif et ajuster `_assert_human_readable` de 025).
- Un chemin qui est un dossier est classé MISSING (`file_exists` faux) : comportement antérieur, acceptable.
- `.uid` de `test_food_wars_032_garde_assertions.gd` : ménage sans effet fonctionnel, accepté.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- Critères revérifiés sur `master` intégré : `test_food_wars_034_diagnostic.gd`, `test_food_wars_025_verification.gd` et `test_food_wars_025_contenu_absent.gd` verts, cas illisible non `pending` (compte non root).
- La ligne console du smoke E2E (« Contenu injouable (…) : fichier introuvable ») est le `push_error` de `GameContent.load_result`, distinct du libellé du lobby et hors des critères de 034 (qui ne visent que la raison et le préfixe du lobby). Filé avec le motif `session_ended` « contenu absent » déjà relevé en revue : **food-wars-040**.

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
