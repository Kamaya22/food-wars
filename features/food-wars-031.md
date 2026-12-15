---
id: food-wars-031
title: '« Partie locale » relancée deux fois fuit ses transports : start_local() ne fait pas table rase'
type: bug
status: done
priority: low
tags: [presentation, reseau, fuite-memoire]
project: food-wars
milestone: M5
created: '2026-08-02'
updated: '2026-12-15'
due: null
depends_on: [food-wars-024]
---

## Context

Relevé en revue de `food-wars-024`, en revérifiant le relevé D2 (« cycle de
références de `InMemoryTransport.pair()` »).

`food-wars-024` a corrigé le sujet à un seul endroit. `MatchSession._open_socket()`
appelle désormais `leave()` en tête, avec un commentaire qui dit pourquoi :

```gdscript
func _open_socket(url: String, code: String, create: bool) -> void:
    # Table rase : sans cela, la NetSession de la partie précédente continuerait de
    # ticker sur un socket périmé pendant que le nouveau transport est sondé.
    leave()
```

`MatchSession.start_local()` est l'autre point d'entrée public qui ouvre une
session, et il ne fait **pas** table rase : il écrase `_transport`, `_session` et
`_dummy` sans rien fermer. Or c'est précisément le mode qui construit une paire
`InMemoryTransport`, dont le cycle de références fort (`a._peers[guest] = b`,
`b._peers[host] = a`) ne se défait que par le `close()` ajouté par `024` — que
seul `leave()` appelle.

Conséquence : deux `start_local()` d'affilée laissent la **première paire de
transports** en mémoire pour la durée du processus. Aucun `leave()` ultérieur ne
la récupère : plus personne ne la référence, et elle se tient toute seule.

## Environnement

- Godot 4.5.1 stable, headless, `gut_cmdln`, `res://tests`
- HEAD `ea8557e` (food-wars-024), suite à 323/323 verts
- Fenêtre 1152×648 (défaut : `project.godot` ne déclare pas de section `[display]`)

## Observé vs attendu

Mesuré par `weakref`, sur le chemin de jeu réel (vrai `InputEventMouseButton`
poussé dans le viewport racine, sur le bouton « Partie locale (sans relais) » du
lobby, deux clics dans la même frame) :

| | après `MatchSession.leave()` |
|---|---|
| transport de la **1ʳᵉ** partie | **encore vivant** |
| `NetSession` de la 1ʳᵉ partie | relâchée |
| transport de la **2ᵈᵉ** partie | relâché |

Attendu : les deux transports relâchés, comme après un second `create_room()` —
où la même mesure rend bien `null`, parce que `_open_socket()` appelle `leave()`.

## Reproduction

Sans interface, trois lignes :

```gdscript
var ms = load("res://presentation/match_session.gd").new()
ms.boot(MatchContent.db())
ms.start_local(1.0, 7)
var first := weakref(ms._transport)
ms.start_local(1.0, 8)
ms.leave()
assert_null(first.get_ref())   # ÉCHOUE : le premier transport survit
```

Par l'interface, tel qu'un joueur peut l'atteindre :

1. Lancer le jeu, lobby affiché.
2. **Double-cliquer** sur « Partie locale (sans relais) ».
3. `Button` émet `pressed` à chaque relâchement, donc deux fois ; et
   `change_scene_to_file()` est différé à la fin de la frame, donc le lobby est
   toujours là pour le second. `_on_local_pressed()` s'exécute deux fois, et
   `start_local()` avec.
4. La paire de transports de la première partie est perdue définitivement.

Vérifié à l'exécution : les deux clics produisent bien deux transports distincts,
et le premier survit à `leave()`.

## Portée

Étroite et sans effet visible : il faut deux `pressed` dans la même frame, et ce
qui fuit est deux `RefCounted` par occurrence. C'est un défaut d'**invariant**,
pas de comportement — `start_local()` est le seul point d'entrée de `MatchSession`
qui laisse une session précédente derrière lui, et l'asymétrie avec
`_open_socket()` est ce qui fait qu'on le relira comme un oubli.

C'est aussi la dernière source connue du message « ObjectDB instances leaked at
exit » sur le chemin de jeu (le reste vient de fichiers de tests qui appairent
sans fermer — voir « Limite connue » dans les notes de `food-wars-024`).

## Causes suspectées

1. **La plus probable** — `start_local()` n'a simplement jamais reçu le `leave()`
   que `_open_socket()` a reçu : le relevé de revue de `021` ne parlait que du
   chemin relais (« un second `create_room` / `join_room` »), et la correction a
   suivi la lettre du relevé.
2. `leave()` ne pouvait pas être appelé en tête de `start_local()` avant que
   `InMemoryTransport.close()` n'existe (il n'existe que depuis `024`) : la
   condition d'une correction symétrique n'était pas réunie au moment où
   `start_local()` a été écrit.
3. Piste secondaire, indépendante — `_on_local_pressed()` ne se protège pas
   contre la ré-entrée alors que `change_scene_to_file()` est différé. Même en
   corrigeant `start_local()`, démarrer deux parties pour un seul geste reste
   discutable ; un garde côté lobby (bouton désactivé après le premier clic)
   traiterait la cause plutôt que l'effet.

## Acceptance criteria

- [x] `MatchSession.start_local()` fait table rase comme `_open_socket()`
- [x] Test rouge d'abord : deux `start_local()` d'affilée, `weakref` sur le
      premier transport, `null` après le second appel
- [x] Le chemin par l'interface est couvert : deux `pressed` sur « Partie locale »
      dans la même frame ne laissent qu'une paire de transports vivante
- [x] La suite reste verte

## Correction (2026-12-15)

**Cause racine** : la cause suspectée n°1. `start_local()` n'avait jamais reçu le
`leave()` de tête que `_open_socket()` a reçu en `024` ; il écrasait `_transport`,
`_session` et `_dummy` sans fermer la partie précédente. La paire
`InMemoryTransport` abandonnée gardait son cycle de références fort, et plus
personne ne pouvait appeler son `close()`. Pour la même raison, un `start_local()`
lancé après un `create_room()` oubliait le socket du relais sans le fermer.

**Correction** (`presentation/match_session.gd`) : `start_local()` appelle
`leave()` en tête, avec un commentaire, comme `_open_socket()`. L'appel est placé
AVANT la garde de contenu `_refuse_without_content()`, dans le même ordre que dans
`_open_socket()`. La garde rappelle `leave()` sur un état déjà propre : c'est sans
effet, et un refus émet toujours exactement un `session_ended`. `leave()` n'émet
aucun signal (`InMemoryTransport.close()` ne prévient personne, et
`WebSocketTransport.close()` met son peer à `null` avant tout sondage) : remplacer
une partie ne parvient donc ni au lobby ni à la coquille de match comme une fin de
partie.

La piste secondaire n°3 (garde anti-ré-entrée dans `_on_local_pressed()`) n'est pas
traitée. Depuis la correction, un double-clic démarre toujours deux parties, mais
la première est détruite immédiatement et rien ne fuit.

**Tests** : `tests/test_food_wars_031_table_rase_locale.gd` (13 tests, dont 5
rouges avant la correction) :
- la reproduction du ticket en trois lignes (`weakref`), ainsi que la destruction
  des deux moitiés de la première paire dès le second `start_local()` ;
- les deux mélanges : `start_local()` suivi de `create_room()` relâche la paire, et
  `create_room()` (avec ou sans `room_ready`) suivi de `start_local()` ferme puis
  relâche le socket ;
- le silence de la table rase : `leave()` n'émet rien, aucun `session_ended` ni
  `session_paused` lors d'un remplacement, et la coquille de match ne passe pas à
  l'écran de fin ;
- le refus de `025` : exactement un `session_ended` par refus, y compris après une
  partie locale (qui est tout de même récupérée) ;
- le chemin par l'interface : deux vrais clics de souris sur « Partie locale »
  dans la même frame, une seule paire vivante.

Suite complète : Scripts 51, 422 tests, 419 réussis, 0 échec, 3 en attente.


## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- Le relecteur n'avait pas noté de trou au-delà du double-clic du lobby. Contre-épreuve sur `master` intégré : `leave()` retiré de `start_local()` → 5 des 13 tests de `test_food_wars_031_table_rase_locale.gd` tombent.
- Croisement (`tests/test_verification_lot_2026_12_15_integration.gd`) : après une partie relais, « Retour au menu » puis « Partie locale » : l'ancien `WebSocketTransport` est relâché (`weakref` nul) et la nouvelle partie n'hérite pas de l'état « terminée ».

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
