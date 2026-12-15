---
id: food-wars-038
title: "Relais injoignable ou fermé avant l'appariement : le lobby reste sur « Connexion au relais… » indéfiniment"
type: bug
status: backlog
priority: medium
tags: [reseau, presentation, lobby]
project: food-wars
milestone: M5
created: '2026-12-15'
updated: '2026-12-15'
due: null
depends_on: [food-wars-035]
---

## Contexte

Relevé pendant la correction de food-wars-035 (run backlog du 2026-12-15).

## Bug constaté

Dans `WebSocketTransport.poll()` (`net/websocket_transport.gd`, branche
`STATE_CLOSED`), la fermeture de notre socket n'est annoncée (`transport_lost`)
que si `_ready` est vrai, c'est-à-dire **après** `room_ready`. Avant
l'appariement — relais arrêté, URL fausse, connexion refusée, réseau coupé
pendant l'attente de l'adversaire — le transport pose `_peer = null` et
**ne prévient personne**.

Le lobby a affiché « Connexion au relais… » au clic sur « Créer » / « Rejoindre »
(`presentation/scenes/lobby.gd`) ; aucun `session_ended` ni `relay_error` ne
vient jamais le remplacer. Le joueur attend sans fin, sans diagnostic.

## Comportement attendu

Un échec de connexion au relais, ou sa perte avant l'appariement, remonte au
lobby comme un message lisible (par ex. « Relais injoignable : <url> ») et
libère la session — les boutons redeviennent utilisables.

## Pistes

- Émettre un signal (ou `relay_error`) sur `STATE_CLOSED` quand `_ready` est faux,
  et le relayer par `MatchSession` en `session_ended` ;
- distinguer « jamais connecté » (échec d'ouverture) de « connecté puis perdu
  pendant l'attente » si le message doit différer ;
- test : `SilentRelay` (fixture de 033) arrêté avant toute trame `room_ready`, et
  une URL sur un port fermé sous Linux.
