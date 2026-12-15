---
id: food-wars-033
title: 'Six tests de pause/verrou échouent sous Linux : le socket « mort » des tests se ferme dès le premier _process'
type: bug
status: backlog
priority: medium
tags: [tests, reseau, presentation, outillage]
project: food-wars
milestone: M5
created: '2026-12-15'
updated: '2026-12-15'
due: null
depends_on: [food-wars-024]
---

## Context

Relevé en vérification de `food-wars-025` (branche `fix/food-wars-025`, HEAD
`592af63`), hors du périmètre de ce ticket. Les six tests ci-dessous échouent, avec
ou sans contenu compilé, et échouaient déjà sur `master` avant le correctif de
`025` :

| Fichier | Test |
|---|---|
| `tests/test_end_to_end_match.gd` | `test_critere2_la_pause_ne_met_pas_fin_a_la_partie` |
| `tests/test_food_wars_024_verification.gd` | `test_critere1_l_invite_traverse_les_trois_ecrans_en_suivant_un_vrai_hote` |
| `tests/test_food_wars_024_verification.gd` | `test_critere2_la_pause_n_est_pas_un_etat_terminal` |
| `tests/test_food_wars_024_verification.gd` | `test_critere2_la_partie_reste_jouable_apres_la_reprise` |
| `tests/test_food_wars_024_verification.gd` | `test_critere2_l_expiration_de_la_fenetre_apres_la_pause_mene_a_l_ecran_de_fin` |
| `tests/test_food_wars_024_verification.gd` | `test_critere3_le_verrou_ne_se_pose_pas_de_lui_meme` |

**Verdict du premier examen : une seule cause, un artefact du banc de test, pas une
panne aléatoire ni un défaut de la pause.** L'échec est déterministe (6/6 à chaque
run observé) et dépend de la plate-forme, pas du hasard.

## Environnement

- Godot 4.5.1 stable (officiel), headless, Linux 6.8 (x86_64)
- GUT 9.5.0, `gut_cmdln`, `-gdir=res://tests`
- Branche `fix/food-wars-025`, HEAD `592af63` ; même résultat sur `master` d'avant
  le correctif (selon le rapport de l'appelant)
- Suite : 362 tests, 6 en échec — toujours ces six-là

## Observé vs attendu

Les six tests passent par `_networked_shell()` : `MatchSession.create_room` /
`join_room` sur `DEAD_URL = "ws://127.0.0.1:9"`, injection à la main de la trame
`room_ready`, puis **au moins un `MatchSession._process(…)`**. Le commentaire de
`DEAD_URL` (`tests/test_food_wars_024_verification.gd:35-38`) suppose qu'on
« injecte les trames à la main plutôt que de sonder ce socket ». Or `_process`
sonde le socket.

Sous Linux, la connexion à `127.0.0.1:9` est refusée immédiatement. Mesuré par une
sonde jetable (non versionnée) :

```
SONDE etat avant=0                       # STATE_CONNECTING juste après room_ready
SONDE peer apres=<null> ended=["peer_lost"]   # après UN MatchSession._process(0.016)
```

Enchaînement : `WebSocketTransport.poll()` voit `STATE_CLOSED`
(`net/websocket_transport.gd:67-69`) alors que `_ready` et `opponent_id` sont posés
par la trame injectée → `peer_disconnected(opponent_id)` →
`NetSession._on_peer_disconnected` (`net/net_session.gd:130-135`) →
`session_aborted("peer_lost")` (hôte) ou `"host_disconnected"` (invité) →
`session_ended` → la coquille de match pose son verrou de fin. D'où, selon le test :
« la pause ne doit PAS poser le verrou de fin », « l'écran de la phase survit à la
pause », « l'invité doit monter l'écran de planning », etc. L'erreur inattendue
`Invalid access to property or key '_outcome' on a base object of type 'Nil'` du
test de l'invité en est la suite directe : le test lit `_outcome` sur un écran de
jugement qui n'a jamais été monté.

Attendu : ces tests vérifient la pause, la reprise et le verrou sans dépendre de la
vitesse à laquelle le système d'exploitation refuse une connexion TCP.

Les tests qui ne sondent pas le socket après `room_ready` (bandeau de pause, reprise
rediffusée, verrou qui résiste à une pause tardive — celui-ci attend justement la
fin) passent ; c'est cohérent avec la cause.

Hypothèse sur l'origine : écrits et verts sous Windows (environnement des tickets
précédents), où un refus de connexion sur localhost n'est signalé qu'après plusieurs
secondes de nouvelles tentatives TCP ; le socket y reste donc en `CONNECTING` pendant
toute la durée du test.

## Reproduction

1. Sous Linux, `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`.
2. Observer les six échecs listés ci-dessus.
3. Contre-épreuve : dans un test jetable, `create_room("ws://127.0.0.1:9")`, injecter
   `{"t":"room_ready","role":"host","seed":4242,"opponent_id":"guest"}` dans
   `MatchSession._transport._dispatch`, appeler `MatchSession._process(0.016)` :
   `session_ended("peer_lost")` est émis immédiatement.

## Portée

Tests uniquement, a priori : le comportement de production (une fermeture du socket
après appariement est terminale) est celui que `net_session.gd` documente. Ne pas
« corriger » la pause en production pour faire passer ces tests. Le message affiché
dans ce cas est un défaut distinct : voir `food-wars-035`.

## Causes suspectées

1. **La plus probable** — le banc de test sonde un vrai `WebSocketPeer` pointé vers
   un port fermé : sa fermeture est un événement réel, dont le délai dépend de l'OS.
   Les tests devraient soit ne pas sonder ce socket (appeler `host_tick` / la vue
   directement), soit remplacer le `WebSocketPeer` par un double qui reste en
   `STATE_OPEN`, soit injecter un transport en mémoire dans `MatchSession`.
2. Le commentaire de `DEAD_URL` affirme une propriété (« on ne sonde pas ce socket »)
   que `_networked_shell()` + `MatchSession._process()` contredisent : l'hypothèse
   n'a jamais été vérifiée sur une plate-forme qui refuse vite.
3. Aucune CI Linux : la suite n'a été vue verte que sous Windows.

## Acceptance criteria

- [ ] Les six tests passent sous Linux headless, avec et sans contenu compilé
- [ ] Ils restent capables d'échouer : vérifié en posant le verrou de fin dès la
      pause (mutation temporaire), avant de la retirer
- [ ] Plus aucun test ne dépend du délai de refus d'une connexion TCP (`DEAD_URL`
      jamais sondé après `room_ready`, ou remplacé par un double)
- [ ] Aucun code de production modifié pour faire passer ces tests
