---
id: food-wars-033
title: 'Six tests de pause/verrou échouent sous Linux : le socket « mort » des tests se ferme dès le premier _process'
type: bug
status: review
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

- [x] Les six tests passent sous Linux headless, avec et sans contenu compilé
- [x] Ils restent capables d'échouer : vérifié en posant le verrou de fin dès la
      pause (mutation temporaire), avant de la retirer
- [x] Plus aucun test ne dépend du délai de refus d'une connexion TCP (`DEAD_URL`
      jamais sondé après `room_ready`, ou remplacé par un double)
- [x] Aucun code de production modifié pour faire passer ces tests

## Correction (2026-12-15)

Branche `fix/food-wars-033`. **Tests uniquement : aucun fichier de production
modifié** (`core/`, `net/`, `presentation/` intacts).

### Cause racine

Confirmée telle que décrite plus haut (cause suspectée n°1). Reproduite sur
`master` (`8a3ec60`) : 362 tests, 6 échecs, exactement les six du tableau. Les
helpers `_networked_shell()` des deux fichiers ouvraient la session sur
`ws://127.0.0.1:9` puis les tests appelaient `MatchSession._process()`, qui sonde
le vrai `WebSocketPeer` : refus immédiat sous Linux → `STATE_CLOSED` →
`peer_disconnected` → `session_ended("peer_lost")` → verrou de fin. Le test de
contre-épreuve ajouté (ci-dessous) observe exactement `["peer_lost"]` sur ce port.

### Correctif

Un **relais muet** propre au banc, `tests/fixtures/silent_relay.gd`
(`class_name SilentRelay`) : un `TCPServer` qui écoute sur `127.0.0.1` (port choisi
par le système) et n'accepte jamais la connexion. Le noyau termine la poignée de
main TCP, la requête de mise à niveau WebSocket reste sans réponse : le
`WebSocketPeer` reste en `STATE_CONNECTING` tant que le relais vit, quel que soit
le système. C'est l'hypothèse que le banc faisait déjà (« socket présent mais
inerte »), rendue vraie partout.

Pourquoi ce choix plutôt qu'un double de `WebSocketPeer` ou une couture
d'injection dans `WebSocketTransport` :
- `WebSocketPeer` est une classe native dont `poll()` / `get_ready_state()` ne
  sont pas surchargeables depuis GDScript ; un double aurait exigé une fabrique
  injectable en production, contraire au critère « aucun code de production
  modifié » ;
- c'est le vrai `WebSocketTransport` et le vrai `MatchSession._process()` qui
  restent exercés, sondage du socket compris — rien n'est court-circuité ;
- le test garde la main : le socket ne change d'état que si le relais s'arrête.

Branchement : `_networked_shell()` de `tests/test_end_to_end_match.gd` et de
`tests/test_food_wars_024_verification.gd` vise désormais `_relay.url()` ; un relais
par test, ouvert en `before_each`, arrêté en `after_each` APRÈS
`MatchSession.leave()` (la file d'attente du serveur est courte et les connexions
jamais acceptées l'occupent jusqu'à `stop()`). `DEAD_URL` est conservé pour les
seuls tests qui ne sondent jamais le socket, avec un commentaire corrigé qui dit
pourquoi. Aucune assertion des six tests n'a été touchée.

Les autres fichiers qui utilisent `DEAD_URL` (`test_lobby_scene.gd`,
`test_food_wars_025_*.gd`) ont été passés en revue : leurs appels à `_process()`
ont lieu sans transport (refus faute de contenu, ou après `leave()`), ou sur une
instance jamais sondée après `room_ready` ; ils ne dépendent pas du délai de refus.

### Garde-fou de régression

`tests/test_food_wars_033_relais_muet.gd` (3 tests) :
- `test_le_relais_muet_retient_le_socket_en_connexion_au_fil_des_frames` —
  60 sondages espacés de temps réel : le socket n'est jamais constaté fermé, reste
  en `STATE_CONNECTING`, et a bien atteint CE relais (`has_pending_client()`) ;
- `test_une_session_ouverte_sur_le_relais_muet_ne_se_termine_pas_d_elle_meme` —
  le chemin exact de `_networked_shell()` (`create_room` + `room_ready` injecté) puis
  60 `_process()` : aucun `session_ended`, session et socket toujours là ;
- `test_contre_epreuve_le_port_ferme_met_fin_a_la_session_la_ou_le_refus_est_rapide`
  — la même mesure sur `ws://127.0.0.1:9` doit observer `["peer_lost"]` sous Linux
  (preuve que la mesure sait échouer) ; `pending` ailleurs, le délai de refus y
  étant inconnu.

### Vérifications

- Mutation temporaire (retirée) : `_on_session_paused` de
  `presentation/scenes/match.gd` pose le verrou de fin → les tests de pause
  échouent (2 dans `test_end_to_end_match.gd`, 3 dans
  `test_food_wars_024_verification.gd`). Les tests restent donc capables d'échouer.
- Suite complète, Linux headless, sans contenu compilé : **365 tests, 362 passent,
  0 échec, 3 pending** — deux exécutions, résultat identique. Avant : 362 / 353 / 6 / 3.
- Avec contenu compilé (`python3 scripts/build_content.py`, puis
  `content/compiled/` supprimé) : **365 / 365**.
- Les avertissements de fuite à la sortie (« resources still in use ») existaient
  déjà sur `master` (6 ressources) ; il en reste 4, hors périmètre.

Aucun défaut réel de pause, reprise ou verrou n'est apparu une fois le banc
corrigé. Rien de `food-wars-035` ni de `food-wars-036` n'a été touché.

## Vérification (2026-12-15)

Branche `fix/food-wars-033`, correctif `21a50ab`, Godot 4.5.1 headless, Linux 6.8,
GUT 9.5.0. Vérification indépendante : **les quatre critères tiennent → `review`.**

### Critère 1 — les six tests passent, avec et sans contenu compilé

- Suite complète sans `content/compiled/`, sur `21a50ab` seul : 3 exécutions,
  **365 / 362 passent / 0 échec / 3 pending** à chaque fois.
- Avec les tests de vérification ajoutés : 3 exécutions, **376 / 373 / 0 / 3**.
- Avec contenu compilé (`python3 scripts/build_content.py`, puis
  `content/compiled/` supprimé) : **376 / 376**.
- Fichiers isolés (`-gtest=`, deux fois chacun) : `test_end_to_end_match.gd`
  24/24, `test_food_wars_024_verification.gd` 18/18,
  `test_food_wars_033_relais_muet.gd` 3/3.

### Critère 2 — les tests savent encore échouer (mutations, toutes retirées)

Chaque mutation appliquée seule, fichiers concernés relancés, puis
`git checkout` ; `git status` propre après chacune.

| Mutation (production) | Échecs provoqués |
|---|---|
| M1 `match.gd` : la pause pose `_ended = true` | 024 : `pause_n_est_pas_un_etat_terminal`, `partie_reste_jouable_apres_la_reprise`, `expiration_de_la_fenetre…` (e2e : 0 — son test de pause ne lit pas le verrou, la vérif 024 le couvre) |
| M1b `match.gd` : la pause appelle `_on_session_ended` | e2e : `la_pause_ne_met_pas_fin_a_la_partie`, `le_depart_de_l_invite_est_annonce…` ; 024 : les trois de M1 |
| M2 `match.gd` : la reprise ne lève pas le bandeau de pause | e2e : `le_retour_de_l_invite_est_annonce_dans_le_bandeau` ; 024 : `partie_reste_jouable_apres_la_reprise`, `critere5_les_libelles…` |
| M2b `net_session.gd` : la reprise ne rediffuse plus (`host_resync` retiré) | 024 : `la_reprise_rediffuse_l_etat_courant_a_l_invite` |
| M3 `websocket_transport.gd` : `room_closed` (expiration des 30 s) ignoré | e2e : `room_closed_mene_l_hote…`, `l_ecran_de_fin_ne_se_fait_pas_ecraser…` ; 024 : `expiration_de_la_fenetre_apres_la_pause_mene_a_l_ecran_de_fin` |
| M4 `match_session.gd` : `_process` émet `session_ended` de lui-même | 024 : 9 échecs dont `le_verrou_ne_se_pose_pas_de_lui_meme` ; e2e : 3 |
| M5 (banc) `SilentRelay.url()` rend `ws://127.0.0.1:9` | exactement les 6 tests du tableau + les 2 garde-fous de `test_food_wars_033_relais_muet.gd` |

M5 confirme que c'est bien le relais qui rend les six tests verts, et que le
garde-fou du correctif tombe en même temps qu'eux.

### Critère 3 — plus aucune dépendance au délai de refus TCP

Revue de chaque usage de `DEAD_URL` dans `tests/` :
- `test_lobby_scene.gd` (`room_ready` hôte/invité) : instance isolée hors de
  l'arbre, jamais sondée ; `l_autoload_ne_garde_aucun_etat_apres_leave` sonde
  après `leave()` (transport nul).
- `test_end_to_end_match.gd` / `test_food_wars_024_verification.gd`
  (`relever021_*`, `relever023_*`, `revue021/023_*`) : aucun `_process`/`poll`, ni
  `await` entre l'ouverture et `leave()`/`close()`.
- `test_food_wars_025_*` : refus sans contenu (transport jamais ouvert), ou
  `room_ready` refusé puis `_process` sur transport relâché (assert_null préalable).
- `test_food_wars_033_relais_muet.gd` : la contre-épreuve, volontairement.
Verrouillé désormais par un détecteur statique (test E ci-dessous).

### Critère 4 — aucun code de production modifié

`git diff master...HEAD --stat -- core net presentation scripts project.godot` :
vide. Les diffs de `test_end_to_end_match.gd` et
`test_food_wars_024_verification.gd` ne touchent que le commentaire de
`DEAD_URL`, `_relay` (`before_each`/`after_each`) et l'URL de `_networked_shell()` :
**aucune assertion modifiée ni retirée**.

### Robustesse du relais muet

- Ordre de démontage : `MatchSession.leave()` puis `_relay.stop()` dans les deux
  `after_each` ; le garde-fou ferme ses sockets (`close()` / `leave()`).
- Port et descripteurs : port réutilisable dès `stop()` ; plus d'écoute après
  `stop()` ; 100 cycles relais + client → aucun descripteur de `/proc/self/fd`
  en plus.
- File d'attente : 32 clients sur un seul relais (un test en ouvre au plus 2),
  500 ms de sondage → aucun ne quitte `STATE_CONNECTING`. Au-delà de la file, le
  noyau ignore les SYN : le client reste en connexion, il n'est pas refusé.
- Durée : 2 s de sondage réel (dans la suite) et 15 s (sonde jetable, hors suite)
  → toujours `STATE_CONNECTING` : pas de délai de poignée de main côté client
  dans `WebSocketPeer` 4.5.1. 300 `_process` de la coquille de match → pas de verrou.
- Relais arrêté en cours de test : le socket tombe, et la session hôte se termine
  par `session_ended(["peer_lost"])` — le chemin de production, donc la
  contre-épreuve du relais tient.
- Avertissements de sortie (« 4 resources still in use », ObjectDB leaked) :
  identiques avant et après l'ajout des tests de vérification ; hors périmètre,
  déjà présents sur `master`.

### Tests ajoutés

`tests/test_food_wars_033_verification.gd` (11 tests) :
- A — arrêt du relais ⇒ socket fermé ; arrêt en pleine partie ⇒ `peer_lost` ;
- B — port libéré, plus d'écoute après `stop()`, 100 cycles sans fuite de descripteur ;
- C — 32 clients en file d'attente, aucun socket fermé ;
- D — 2 s de temps réel, 300 ticks de la coquille de match ;
- E — détecteur statique : aucune fonction de `tests/` ne sonde `DEAD_URL` après
  `room_ready` ; les deux `_networked_shell()` visent `_relay.url()` (échoue si
  l'un revient au port mort — vérifié) ; contre-épreuve du détecteur.

Limite connue du détecteur E : il lit chaque fonction isolément ; un helper qui
ouvrirait `DEAD_URL` pour un appelant qui sonde ne serait vu que pour les deux
helpers nommés.

Aucun nouveau défaut hors périmètre relevé ; aucun ticket ouvert.
