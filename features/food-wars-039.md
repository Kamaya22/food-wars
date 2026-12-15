---
id: food-wars-039
title: "En réseau, l'hôte refuse tout retrait d'ingrédient ou d'action de l'invité : l'index arrive en flottant après JSON"
type: bug
status: backlog
priority: high
tags: [reseau, coeur, protocole, planning]
project: food-wars
milestone: M5
created: '2026-12-15'
updated: '2026-12-15'
due: null
depends_on: [food-wars-028]
---

## Contexte

Relevé pendant la vérification IVVQ groupée du lot backlog du 2026-12-15, par le
test d'intégration `tests/test_verification_lot_2026_12_15_integration.gd` (vraie
partie hôte + invité sur de vrais sockets WebSocket, relais `PairRelay`). Défaut
antérieur au lot, hors des critères des tickets 026 à 036 : aucun test ne faisait
passer un retrait d'invité par le fil (`test_net_session.gd`,
`test_integration_net_match.gd` et `test_end_to_end_match.gd` n'en envoient pas).

## Environnement

- Godot 4.5.1 stable, headless, Linux, GUT 9.5.0
- Branche `verif/backlog-2026-12-15`, depuis `master` à `c7ccf70`

## Bug constaté

Chez l'invité, un double-clic sur une ligne de « Mon panier » ou de « Ma
timeline » envoie `{"type": "remove_ingredient" | "remove_action", "index": <int>}`.
L'intention traverse `Protocol.serialize` / `deserialize` (`JSON.stringify` /
`JSON.parse`), et **`JSON.parse` rend tout nombre en `float`** : l'hôte reçoit
`"index": 2.0`. `Intents.validate_shape` (`core/intents.gd:28`) exige
`typeof(intent.get("index")) == TYPE_INT` et répond :

```
{ "type": "intent_rejected", "reason": "forme: index entier requis" }
```

Observé (événements de l'hôte, test d'intégration) :
`ingredient_added` ×3, `action_added` ×2, puis deux `intent_rejected` « forme:
index entier requis » pour les deux retraits. L'état de l'hôte ne bouge pas, et
l'invité lit « Action refusée : forme: index entier requis ».

Conséquence : **en partie réseau, l'invité ne peut retirer aucun ingrédient ni
aucune action**, quel que soit le contenu. L'hôte (et la partie locale, où
`InMemoryTransport` passe le Dictionary sans JSON) n'est pas touché, ce qui
explique que la suite soit verte.

## Comportement attendu

Un retrait envoyé par l'invité est appliqué chez l'hôte comme le même retrait fait
par l'hôte : l'index entier envoyé désigne le créneau cliqué (vérifié sur le fil
par le test d'intégration, critère de 028), et ce créneau est retiré.

## Reproduction

1. Partie réseau (relais réel ou `PairRelay`), l'invité ajoute « tomate » puis
   « sucre ».
2. Double-clic sur « Sucre » dans « Mon panier » de l'invité.
3. Observé : l'hôte refuse « forme: index entier requis » ; « Sucre » reste.

Sans réseau : `Intents.validate_shape(Protocol.read_intent(Protocol.deserialize(
Protocol.serialize(Protocol.build_intent(1, PlanningPresenter.remove_ingredient(0)))))["intent"])`
rend `ok == false`.

## Causes suspectées

1. `core/intents.gd` : la garde de forme teste le type exact `TYPE_INT`, alors que
   tout nombre venu de JSON est un `float`. Accepter un `float` entier
   (`is_equal_approx(v, round(v))`) puis le convertir est une piste, mais touche
   `core/`.
2. `net/protocol.gd::read_intent` rend l'intention telle que JSON l'a produite ;
   la couche réseau pourrait restaurer les types attendus (index → `int`) avant de
   la remettre au cœur, `core/` restant intact.
3. `int(intent["index"])` dans `GameCore._plan_remove_*` ne suffirait pas : la
   garde de forme refuse avant.

## Acceptance criteria

- [ ] Un `remove_ingredient` et un `remove_action` envoyés par l'invité, passés par
      JSON, sont appliqués chez l'hôte au bon index
- [ ] Un index non entier (`1.5`, chaîne) reste refusé
- [ ] Test de régression sur le trajet réseau réel : le passage « 028 » de
      `test_verification_lot_2026_12_15_integration.gd` peut alors affirmer l'état
      de l'hôte après les clics, et plus seulement l'index lu sur le fil
