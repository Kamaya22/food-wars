---
id: food-wars-036
title: "WebSocketTransport.poll() n'est pas réentrant : fermer le socket depuis un handler de signal fait planter la boucle de paquets"
type: bug
status: backlog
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
