# food-wars-024 — Partie complète jouable à la main, de bout en bout

Source : `docs/superpowers/plans/2026-08-02-food-wars-plan4-couche-presentation.md`, tâche **T9**,
plus les relevés de revue reportés ici par les tickets `021`, `022` et `023`.

Point de départ : **281** tests verts. Résultat après implémentation : **305** (+24).
Après vérification IVVQ puis correction de revue : **325** verts.

## Critères d'acceptation du ticket → où ils sont servis

| Critère | Servi par |
|---|---|
| 1. Duel complet menu → lobby → planning → exécution → jugement à la souris | §A |
| 2. Déconnexion de l'invité : pause visible puis reprise dans la fenêtre 30 s | §B |
| 3. `room_closed` et `host_left` mènent à un écran de fin explicite | §C |
| 4. La suite de tests headless reste verte | §F |
| 5. `docs/MANUAL-E2E.md` mis à jour pour le client graphique | §G |

## A — Parcours complet à la souris (critère 1)

- [x] Test de parcours : lobby → « Partie locale » → planning → prêt → exécution → jugement,
      en n'actionnant que des signaux de geste réels (`Button.pressed`, `ItemList.item_activated`)
- [x] Le retour au lobby depuis le jugement redémarre une partie neuve
- [x] Observé au rendu (sonde jetable) : les cinq écrans, verdict VICTOIRE compris

## B — Bandeau de panne réseau (critère 2)

- [x] `match.gd` s'abonne à `session_paused` / `session_resumed` / `session_ended`
- [x] Pause visible : « guest s'est déconnecté — 30 s pour revenir… »
- [x] Reprise visible : « guest est de retour. »
- [x] Les trois transitions pilotées par les **vraies trames du relais**, pas par des
      signaux émis à la main

## C — Écran de fin explicite (critère 3)

- [x] Chaîne vérifiée de bout en bout : trame `host_left` / `room_closed` → transport →
      couche réseau → `session_ended` → écran
- [x] La coquille bascule sur un écran de fin et **verrouille** l'aiguillage (`_ended`)
- [x] Cause nommée en clair, bouton « Retour au menu »
- [x] Bouton « Quitter la partie » de la coquille (abandon en cours de partie)

## D — Relevés de revue reportés ici

### D1 — `_open_socket()` laissait une session périmée (revue de `021`) — **corrigé**

- [x] Test rouge d'abord : la session, le rôle et l'identité survivaient à un second `create_room`
- [x] `MatchSession._open_socket()` appelle `leave()` en tête

### D2 — Cycle de références de `InMemoryTransport.pair()` (revue de `021`) — **corrigé**

- [x] `InMemoryTransport.close()` casse le cycle des deux côtés ; `leave()` l'appelle
- [x] Mesuré : la sonde en jeu réel ne rapporte plus « ObjectDB instances leaked at exit ».
      Le message subsiste sous GUT, dû à des tests qui appairent sans fermer — hors sujet ici.

### D3 — La frontière de `presentation/` n'était gardée par aucun test (revue de `022`) — **fait**

- [x] Balayage de `presentation/` sur `GameCore|NetSession|Protocol.|Reconciler|Transport`,
      `match_session.gd` seul exempté, + un garde contre l'exemption devenue vide
- [x] Garde non vide, prouvé : il a attrapé un `NetSession` dans un commentaire que je venais
      d'écrire dans `match.gd`

### D4 — `judgment_screen.gd:75` n'était couvert par rien (revue de `022`) — **fait**

- [x] Test avec la recette de `tests/test_lobby_scene.gd:193`. **La réserve de `023` était
      fausse** : `change_scene_to_file` est parfaitement exerçable sous `gut_cmdln`.

### D5 — Fermeture de socket dans `leave()` (revue de `023`) — **mesuré, pas de fuite**

- [x] Mesure (weakref) : `leave()` relâchait déjà sa dernière référence, le `WebSocketPeer`
      tombait avec elle. **Ce n'était pas une fuite** — la réserve est levée, pas « corrigée ».
- [x] Ajouté quand même, et pour d'autres raisons : `ITransport.close()` (fermeture explicite,
      sans dépendre du passage du ramasse-miettes) et un `send()` qui refuse d'écrire dans un
      socket non ouvert — celui-là corrige une vraie nuisance, du bruit d'erreur moteur à
      chaque frame pendant la frame où le socket tombe.

### D6 — `PRESET_CENTER` sur un `VBoxContainer` de taille nulle (revue de `021`) — **corrigé**

- [x] Mesuré : le centre du bloc tombait à y=395 au lieu de 300, décalé d'une demi-hauteur
- [x] `CenterContainer` à la place du preset ; vérifié au rendu (bloc à 366,229 / 420×190,
      centre exactement (576, 324) dans une fenêtre 1152×648)
- [x] Garde vérifié par régression volontaire : il retombe si on remet `PRESET_CENTER`

## E — Checklist manuelle (relevé n°2 de la revue de `022`)

- [x] Sections A/B/C écrites dans `docs/MANUAL-E2E.md`
- [x] **Section A déroulée pour de vrai**, via une sonde jetable qui rend les écrans dans une
      fenêtre et capture des PNG (supprimée depuis). Observé :
      - lobby centré ; écran de planning à 1152×559, il tient bien par le `SIZE_EXPAND_FILL`
        du `_slot` — la réserve du ticket est levée ;
      - grisé visible : 2 ingrédients sur 4 à budget 1 ; `Sabotage` grisée avec son infobulle
        « carte contextuelle jouable seulement en exécution » ;
      - « Action refusée : budget insuffisant » ;
      - jugement : `gras 4.5 + umami 25.5 = 30.0`, exactement le score affiché ;
      - écran de fin : en-tête, cause en clair, bouton.
      - Les cinq colonnes tiennent à 1152 px (1083 px requis, 69 px de marge) → garde ajouté,
        vérifié à 800 px où il tombe.
- [ ] **Non exécuté, et à ne pas cocher** : sections B et C, qui demandent deux instances
      graphiques + le relais Node, donc un opérateur humain. Leur *câblage* est couvert par
      `tests/test_end_to_end_match.gd` (vraies trames du relais → texte affiché) ; ce qui
      reste non observé est leur rendu et la simultanéité réelle entre deux fenêtres.
- [ ] **Non exécuté** : point 7 de la section A, le survol qui affiche l'infobulle. Le *texte*
      de l'infobulle est vérifié ; son affichage au survol demande une souris.

## F — Suite verte (critère 4)

- [x] `godot --headless --import` puis GUT complet : **325/325 verts**
- [x] `tests/test_end_to_end_match.gd` inscrit dans `VERIFICATION_TEST_FILES`
- [x] Cumuls du plan recalés : point de départ 229 → **273**, cumuls → 325. Bloqué une fois
      en revue sur ce point : les neuf lignes « Expected : … N tests » des tâches n'étaient
      gardées par rien et sont restées périmées. Elles le sont désormais.

## G — Documentation (critère 5)

- [x] `docs/MANUAL-E2E.md` : section « Couche de présentation (Plan 4) », §A/B/C
- [x] Plan T9 aligné sur le code réellement livré (écran de fin, fichiers touchés,
      réserve fausse de T8 corrigée dans le récapitulatif)

## Notes d'exécution

### Un garde de frontière qui prouve tout de suite qu'il n'est pas vide

Le test de frontière de D3 est passé au vert dès son écriture — ce qui, seul, ne prouve
rien. Il s'est trouvé qu'il est tombé à l'itération suivante, sur le mot `NetSession`
figurant dans un commentaire que je venais d'ajouter à `match.gd`. Le commentaire a été
réécrit sans nommer le type, et porte désormais l'avertissement. Le plan portait déjà cette
mise en garde à un autre endroit (ligne 1725) : elle était juste.

### Deux réserves de revue levées plutôt que corrigées

Le ticket demandait explicitement d'**instruire avant d'agir** sur D5, et c'était le bon
réflexe : la fuite de socket supposée n'existait pas. Même chose pour la coupure supposée
des colonnes de planning — j'avais mal lu la capture, la mesure dit qu'elles tiennent. Dans
les deux cas un garde a été posé quand même, mais aucune « correction » d'un défaut
imaginaire n'a été écrite.

### Ce que la sonde de rendu a réellement rapporté

La sonde a servi deux fois : une fois pour confirmer des corrections (centrage, grisé,
infobulle, somme du détail de score), et une fois pour attraper un défaut qu'aucun test
n'aurait signalé — l'écran de fin empilait trois fois « Partie interrompue » (en-tête,
bandeau, titre de l'écran). Le titre a sauté.

### Limite connue, non traitée

`InMemoryTransport.pair()` est appelé sans `close()` par plusieurs fichiers de tests
(`test_net_session.gd`, `test_presentation_plan4_contract.gd`), qui continuent donc de fuir
leurs paires : le message « ObjectDB instances leaked at exit » reste visible en fin de run
GUT. Le chemin de jeu, lui, ne fuit plus. Nettoyer les tests est hors du périmètre de ce
ticket et sans effet sur le produit.
