---
id: food-wars-034
title: 'Contenu présent mais inutilisable : diagnostic trompeur (« JSON invalide » pour un fichier illisible, « Contenu introuvable » pour un fichier présent)'
type: bug
status: backlog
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

- [ ] Un fichier présent mais illisible donne une raison qui parle de lecture, pas
      de JSON
- [ ] Le lobby n'écrit plus « introuvable » pour un fichier trouvé ; le cas du
      clone frais garde un message qui cite `python scripts/build_content.py`
- [ ] Les tests de `tests/test_food_wars_025_verification.gd` et
      `tests/test_food_wars_025_contenu_absent.gd` restent verts (en ajustant les
      libellés attendus si besoin)
