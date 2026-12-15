---
type: guide
milestone: [M4, M5]
aliases: [Checklist E2E manuelle]
tags: [food-wars/guide]
related:
  - "[[relay/README]]"
  - "[[food-wars-019]]"
  - "[[food-wars-024]]"
---
# Food Wars — Smoke-test E2E manuel (transport réseau réel)

Vérifie le chemin socket réel que GUT ne couvre pas (`WebSocketPeer` +
relais Node). À exécuter après tout changement de `relay/` ou
`net/websocket_transport.gd`.

## Pré-requis
- Node ≥ 18, Godot 4.5 (binaire `godot` sur le PATH).
- Une fois : `cd relay && npm install`.

## 1. Démarrer le relais
```bash
cd relay && npm start
# -> "Food Wars relay en écoute sur ws://localhost:8080"
```

## 2. Lancer l'hôte (terminal 2)
```bash
godot --headless -s scripts/net_smoke.gd -- host ws://localhost:8080
# -> "[host] CODE DE ROOM = XXXX"
```
✅ Attendu : un code de room à 4 caractères s'affiche.

## 3. Lancer l'invité (terminal 3), avec le code
```bash
godot --headless -s scripts/net_smoke.gd -- join ws://localhost:8080 XXXX
```
✅ Attendu :
- les deux affichent « room prête » avec la **même** seed et les rôles host/guest ;
- l'hôte joue le match et affiche « MATCH TERMINÉ — résultat: {winner:…} » ;
- l'invité affiche « vue finale reçue — phase FINISHED » ;
- les deux processus se terminent (exit 0).

## 4. Reconnexion (manuel)
- Relancer hôte + invité ; pendant que l'hôte attend/joue, tuer le process invité
  (Ctrl-C) **avant** la fin.
✅ Attendu côté relais/hôte : l'hôte ne plante pas ; un `peer_left` est routé
  (pause). Relancer l'invité avec le **même** code dans les 30 s.
✅ Attendu : l'hôte reçoit `peer_rejoined` (resync), l'invité reçoit une nouvelle
  `room_ready` et resynchronise. Au-delà de 30 s : l'invité obtient `unknown_code`
  (room fermée).

## 5. Déconnexion hôte
- Tuer l'hôte pendant une partie.
✅ Attendu : l'invité reçoit `host_left` → `session_aborted("host_disconnected")`.

## En cas d'échec
Noter le terminal fautif et le message. Le dispatch (parsing/mapping) est couvert
par `tests/test_websocket_transport.gd` et `relay/relay.test.js` ; un échec ici
pointe donc vers le vrai I/O socket (`connect_to_url`/`poll`/`send_text`) ou le
câblage `ws` de `relay/server.js`.

---

# Couche de présentation (Plan 4) — client graphique

Les sections ci-dessus pilotent `scripts/net_smoke.gd`, sans écran. Celles qui
suivent vérifient le **client graphique** : elles ne demandent que `godot` (plus le
relais pour la section B).

Ce qui est déjà couvert automatiquement — et n'a donc pas à être re-vérifié à la
main — est le **câblage** : `tests/test_end_to_end_match.gd` joue une partie
entière en n'actionnant que les signaux qu'émettent les vrais gestes de souris
(`Button.pressed`, `ItemList.item_activated`, qui EST le double-clic), et injecte
les vraies trames du relais.

Le **geste de souris lui-même** l'est aussi, depuis la revue de 024 :
`tests/test_food_wars_024_verification.gd` pousse de vrais `InputEventMouseButton`
dans un viewport dimensionné à la fenêtre livrée (1152×648). C'est le moteur qui
désigne le widget touché, donc un bouton hors écran, de taille nulle ou recouvert
fait tomber le test — et la géométrie des cinq colonnes du planning y est mesurée,
avec sa contre-épreuve en fenêtre étroite.

Ce qui reste ici est ce qu'aucun test headless ne peut voir : **le rendu** —
apparence du grisé, infobulles réellement affichées, lisibilité — et la
**simultanéité réelle** entre deux fenêtres (sections B et C).

## A. Partie locale (aucun relais requis)

1. `godot` → le lobby s'affiche, **bloc centré** dans la fenêtre, champ relais
   pré-rempli `ws://localhost:8080`.
2. « Partie locale » → écran de planning, budget 10, les cinq colonnes occupent
   la fenêtre (le `PlanningScreen` est un `Control` nu : il ne tient que par le
   `SIZE_EXPAND_FILL` du `_slot` de la coquille — c'est ce point qui le vérifie).
3. Composer un plat : double-cliquer des ingrédients. Les trop chers sont **grisés**
   (`set_item_disabled`) et ne réagissent pas au double-clic. Ajouter 2-3 actions,
   puis « Je suis prêt ».
4. Exécution : la timeline se coche (`✔` / `▶` / `…`), la ligne adversaire
   affiche son avancement et son **nombre** de cartes, jamais leur identité.
5. Exécution : la liste « Événements » reçoit au moins une ligne `⚡ …` (tirage
   aléatoire — relancer si besoin, mais vide sur trois parties = câblage cassé).
6. Une Intention refusée par le cœur affiche « Action refusée : … » sous le budget,
   à l'écran de planning. Geste le plus simple : ajouter un 7ᵉ ingrédient.
7. Survoler une carte grisée de « Ma main » : l'**infobulle** donne le motif rendu
   par le presenter (`set_item_tooltip`). C'est le seul point de toute la checklist
   qui exige un survol.
8. Jugement : VICTOIRE / DÉFAITE / ÉGALITÉ + les deux scores.
9. Jugement : « Les deux plats » liste les six statistiques avec les deux valeurs,
   et « Détail du score » une ligne par critère avec son poids ; la somme des points
   « moi » retombe sur le score affiché.
10. « Retour au menu » (écran de jugement) → lobby, et une nouvelle partie démarre
    propre. Distinct de « Quitter la partie » (coquille), qui abandonne en cours.

## B. Partie en réseau réel (deux instances + relais)

1. `cd relay && npm start` dans un terminal.
2. Instance A : « Créer une room » → un code s'affiche dans le lobby.
3. Instance B : saisir le code → « Rejoindre ». Les deux basculent sur l'écran
   de match.
4. Jouer des deux côtés : chaque geste d'un joueur apparaît chez l'autre au
   snapshot suivant.
5. Vérifier que la main adverse n'est **jamais** visible (seul son nombre de
   cartes l'est).
6. Les deux prêts → l'exécution démarre simultanément des deux côtés.
7. Le jugement affiche le même score des deux côtés, avec VICTOIRE d'un côté et
   DÉFAITE de l'autre.

## C. Pannes réseau

1. En pleine partie, fermer l'instance **invité** → l'hôte affiche dans son
   bandeau « guest s'est déconnecté — 30 s pour revenir… », et **garde l'écran de
   la phase en cours** : la pause est transitoire.
2. Relancer l'invité et rejoindre avec le même code dans la fenêtre → le bandeau
   passe à « guest est de retour. » et l'invité retrouve l'état courant (resync).
3. Laisser expirer les 30 s → l'hôte bascule sur l'**écran de fin** : en-tête
   « PARTIE INTERROMPUE », cause en clair « L'adversaire ne s'est pas reconnecté
   dans la fenêtre de 30 s. », et un bouton « Retour au menu ». L'écran de phase a
   disparu — la partie n'a plus l'air jouable, parce qu'elle ne l'est plus.
4. Fermer l'instance **hôte** → l'invité bascule sur le même écran de fin, avec la
   cause « L'hôte a quitté la partie. » (déconnexion hôte terminale, Plan 3-bis).
5. Depuis cet écran de fin, « Retour au menu » ramène au lobby, et **créer ou
   rejoindre une seconde room y fonctionne** — c'est le chemin qui laissait
   auparavant une session périmée tourner sur un socket mort.
