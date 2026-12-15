---
id: food-wars-036
title: "WebSocketTransport.poll() n'est pas réentrant : fermer le socket depuis un handler de signal fait planter la boucle de paquets"
type: bug
status: done
priority: low
tags: [reseau, robustesse]
project: food-wars
milestone: M5
created: '2026-12-15'
updated: '2026-12-15'
due: null
depends_on: [food-wars-025]
---

## Contexte

Relevé (non bloquant) de la revue de code de food-wars-025.

## Bug constaté

`WebSocketTransport.poll()` (`net/websocket_transport.gd:65-66`) dépile les paquets
dans une boucle `while _peer.get_available_packet_count() > 0: _dispatch(...)`.
`_dispatch` émet des signaux de manière synchrone (`room_ready`, `room_created`,
`message_received`…). Si un handler de l'un d'eux appelle `close()` sur ce
transport — ce que fait `MatchSession._on_room_ready()` via
`_refuse_without_content()` → `leave()` depuis food-wars-025 — `_peer` passe à
`null` au milieu de la boucle, et la condition suivante de la boucle lève :

```
SCRIPT ERROR: Invalid call. Nonexistent function 'get_available_packet_count' in base 'Nil'.
```

Une seule erreur, pas de cascade, et le chemin n'est **pas atteignable dans le jeu
livré** aujourd'hui : le contenu ne change qu'à travers `boot()` / `boot_from_file()`
(appelés seulement par les tests), et `_open_socket()` refuse déjà avant de se
connecter. Les tests de 025 appellent `_dispatch()` directement et ne passent pas
par `poll()`, d'où l'angle mort.

## Comportement attendu

Un handler de signal peut fermer le transport sans faire planter `poll()` :
la boucle s'arrête proprement dès que `_peer` n'est plus là.

## Pistes

- Dans `poll()`, revérifier `_peer != null` après chaque `_dispatch` (et avant la
  branche `STATE_CLOSED`) — correctif local au transport, couvre tous les signaux ;
- et/ou différer le `leave()` de `_on_room_ready` (`call_deferred`).

Test de non-régression attendu : un handler connecté à `room_ready` qui appelle
`close()`, piloté par `poll()` sur un faux peer qui livre le paquet `room_ready`.

## Acceptance criteria

- [x] Un handler de `room_ready` qui appelle `close()` ne fait pas planter `poll()` :
  aucune erreur, et la boucle s'arrête (aucun paquet dépilé après la fermeture)
- [x] Idem pour `room_created`, `message_received`, `relay_error`,
  `peer_disconnected`, et pour un handler de `transport_lost` (branche
  `STATE_CLOSED`)
- [x] Test de non-régression piloté par `poll()` sur un vrai socket qui livre
  `room_ready` suivi d'autres paquets

## Correction (2026-12-15)

**Cause racine.** `poll()` relisait le champ `_peer` à chaque tour de la boucle
`while _peer.get_available_packet_count() > 0`, alors que chaque `_dispatch()`
émet ses signaux de manière synchrone. Un handler qui fermait le transport
(`close()` → `_peer = null`) faisait lever la condition suivante sur `Nil`.
Reproduit pour les cinq signaux émis par `_dispatch` (`room_ready`,
`room_created`, `message_received`, `relay_error`, `peer_disconnected`) :
« Cannot call method 'get_available_packet_count' on a null value ». Défaut voisin
dans la branche `STATE_CLOSED` : un handler de `transport_lost` qui fermait PUIS
rouvrait le transport voyait son nouveau socket effacé par le `_peer = null` qui
suit l'émission.

**Correctif** (`net/websocket_transport.gd`, local au transport) :
- `poll()` travaille sur le socket sondé (`var peer := _peer`) et la boucle
  s'arrête dès que `_peer` n'est plus lui (`while _peer == peer and …`) : fermé
  OU rouvert par un handler, plus rien n'est dépilé de l'ancien socket.
- Branche `STATE_CLOSED` : `transport_lost` est toujours émis AVANT la remise à
  null (food-wars-035 inchangé), mais `_peer` n'est remis à null que s'il est
  encore le socket sondé.
- `_dispatch_control("room_ready")` : si un handler de `room_ready` a fermé le
  transport (`_ready` repassé à faux par `close()`), `peer_connected` n'est plus
  émis — il n'y a plus d'adversaire à annoncer.

Pas de `call_deferred` dans `MatchSession._on_room_ready()` : le correctif du
transport couvre tous les signaux et tous les appelants.

**Même motif ailleurs (examiné, pas de défaut).** `InMemoryTransport.drop()` et
`announce_connected()` itèrent sur `_peers.keys()`, une copie, et `pair()` ne relie
qu'un seul pair ; `send()` n'émet qu'une fois. `NetSession._broadcast()` émet
`events_produced` avant d'itérer `_peers` (non modifié par `close()`) et
`_transport` n'est jamais remis à null : un transport fermé ignore `send()`. Deux
tests de garde le figent.

**Tests.** `tests/test_food_wars_036_poll_reentrant.gd` (11 tests). Les paquets
arrivent par un vrai socket : nouveau banc `tests/fixtures/scripted_relay.gd`
(`ScriptedRelay`, pendant bavard de `SilentRelay`) — `TCPServer` +
`WebSocketPeer.accept_stream()`, poignée de main réelle, trames envoyées sous la
dictée du test. `WebSocketPeer` étant natif et non surchargeable, aucun faux peer ni
point d'injection dans le code de production. Les trames sont accumulées dans la
file du socket client (sonde du peer natif, qui ne dépile rien) pour qu'un SEUL
`poll()` du transport en ait plusieurs à traiter ; une contre-épreuve vérifie
qu'il les dépile toutes sans fermeture. Couvre : fermeture depuis `room_ready`,
`room_created`, `message_received`, `relay_error`, `peer_disconnected` ; handler
qui ferme puis rouvre ; `transport_lost` qui ferme, et qui ferme puis rouvre ;
gardes `InMemoryTransport.drop()` et `NetSession.events_produced`. Avant le
correctif : 6 échecs sur 11 (erreur sur `Nil`, ou socket rouvert effacé).

Suite complète : Scripts 55, 455 tests, 452 réussis, 0 échec, 3 en attente.

## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Revue de code (2026-12-15)

Verdict : **done**. Critères d'acceptation : 3/3 vérifiés.

- `room_ready` qui ferme : aucune erreur, boucle arrêtée, `peer_connected` non émis.
- `room_created`, `message_received`, `relay_error`, `peer_disconnected`,
  `transport_lost` (ferme, et ferme puis rouvre) : couverts, verts.
- Non-régression par `poll()` sur un vrai socket (`ScriptedRelay`) : contre-épreuve
  sur le transport de master : 6 échecs sur 11, comme annoncé.

Suite complète : Scripts 55 (= 55 fichiers `test_*.gd`), 455 tests, 452 réussis,
0 échec, 3 en attente. Fichier 036 : 5 passages verts, plus 6 passages verts sous
charge CPU (2 x nproc boucles actives). Les messages « ObjectDB instances leaked » et
« 16 resources still in use » de fin de suite sont identiques sur master (existaient déjà) ;
le fichier 036 lancé seul n'en produit aucun.

Relevés non bloquants :
- `tests/test_food_wars_036_poll_reentrant.gd:178` : le test « handler qui rouvre »
  (depuis `room_ready`) passe aussi sans le correctif ; il n'affirme ni l'absence
  de `peer_connected` après réouverture, ni que l'ancien socket n'est plus dépilé
  (le nouveau socket n'a de toute façon aucun paquet). Garde utile, pas discriminante.
- `net/websocket_transport.gd:72-81` (antérieur, hors périmètre) : la branche
  `STATE_CLOSED` remet `_peer` à null sans repasser `_ready` à faux.
- `peer_connected` n'a aucun écouteur en production (seulement des tests) ; la
  reconnexion passe par `peer_rejoined` → `peer_resumed`, non touché.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- Trou de revue comblé : test discriminant de réouverture (`tests/test_verification_lot_2026_12_15.gd`). Un handler de `room_ready` ferme puis rouvre : aucun `peer_connected`, le snapshot en file sur l'ancien socket n'est pas dépilé, le nouveau socket est conservé et envoie sa propre trame `create`.
- Mutation (transport d'avant le correctif) : ce test tombe (`peer_connected` émis `["guest"]`), là où l'ancien test de 036 passait.
- Toutes les parties d'intégration passent par la vraie boucle `poll()` sans erreur moteur.

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
