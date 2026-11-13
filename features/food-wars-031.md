---
id: food-wars-031
title: '« Partie locale » relancée deux fois fuit ses transports : start_local() ne fait pas table rase'
type: bug
status: backlog
priority: low
tags: [presentation, reseau, fuite-memoire]
project: food-wars
milestone: M5
created: '2026-08-02'
updated: '2026-08-02'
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

- [ ] `MatchSession.start_local()` fait table rase comme `_open_socket()`
- [ ] Test rouge d'abord : deux `start_local()` d'affilée, `weakref` sur le
      premier transport, `null` après le second appel
- [ ] Le chemin par l'interface est couvert : deux `pressed` sur « Partie locale »
      dans la même frame ne laissent qu'une paire de transports vivante
- [ ] La suite reste verte

