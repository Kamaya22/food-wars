class_name PlanningPresenter
extends RefCounted

# Pur : (vue, contenu) → lignes affichables, et (saisie) → dict d'Intention.
# Aucun Node, aucun accès à l'état de jeu, aucun accès réseau.
#
# Les bornes de partie ne sont pas dans la vue (get_view rend phase,
# phase_time_left, result, you, opponents) : on les lit dans db.match_config,
# que le client a déjà chargé. Aucune modification de core/ n'est nécessaire.

static func _you(view: Dictionary) -> Dictionary:
    return view.get("you", {})

static func _sorted_ids(d: Dictionary) -> Array:
    var ids: Array = d.keys()
    ids.sort()
    return ids

static func budget_text(view: Dictionary) -> String:
    return "Budget restant : %d" % int(_you(view).get("budget_left", 0))

static func ingredient_catalog(db: ContentDB, view: Dictionary) -> Array:
    var you := _you(view)
    var budget: int = int(you.get("budget_left", 0))
    var chosen: int = (you.get("ingredients", []) as Array).size()
    var room_left: bool = chosen < db.match_config.ingredients_per_player_max
    var rows: Array = []
    for id in _sorted_ids(db.ingredients):
        var ing: IngredientRes = db.ingredients[id]
        rows.append({
            "id": ing.id,
            "name": ing.display_name,
            "cost": ing.cost,
            "affordable": room_left and ing.cost <= budget,
        })
    return rows

static func chosen_ingredients(db: ContentDB, view: Dictionary) -> Array:
    var rows: Array = []
    var ids: Array = _you(view).get("ingredients", [])
    for i in range(ids.size()):
        var ing: IngredientRes = db.ingredients[ids[i]]
        rows.append({"index": i, "id": ing.id, "name": ing.display_name, "cost": ing.cost})
    return rows

static func action_catalog(db: ContentDB, view: Dictionary) -> Array:
    var used: int = (_you(view).get("timeline", []) as Array).size()
    var addable: bool = used < db.match_config.timeline_actions_max
    var rows: Array = []
    for id in _sorted_ids(db.actions):
        var act: ActionRes = db.actions[id]
        rows.append({"id": act.id, "name": act.display_name, "addable": addable})
    return rows

static func timeline_rows(db: ContentDB, view: Dictionary) -> Array:
    var rows: Array = []
    var ids: Array = _you(view).get("timeline", [])
    for i in range(ids.size()):
        var act: ActionRes = db.actions[ids[i]]
        rows.append({"index": i, "id": act.id, "name": act.display_name})
    return rows

static func dish_rows(view: Dictionary) -> Array:
    var dish: Dictionary = _you(view).get("dish", {})
    var rows: Array = []
    for k in Stats.KEYS:
        rows.append({"key": k, "value": int(dish.get(k, 0))})
    return rows

# Rejoue la règle de CardResolver.is_playable à partir de la SEULE vue. La vue est
# déjà relative à son lecteur (you / opponents), ce qui suffit à désigner la cible.
# Duplication assumée, verrouillée par tests/test_card_playability_equivalence.gd.
static func card_playable(view: Dictionary, card: CardRes) -> Dictionary:
    var phase: int = int(view.get("phase", GameState.Phase.PLANNING))
    if card.type == CardRes.Type.GLOBAL:
        if phase == GameState.Phase.PLANNING or phase == GameState.Phase.EXECUTION:
            return {"ok": true, "error": ""}
        return {"ok": false, "error": "carte globale hors phase jouable"}
    if phase != GameState.Phase.EXECUTION:
        return {"ok": false, "error": "carte contextuelle jouable seulement en exécution"}
    var target: Dictionary = _target_of(view, card)
    if String(_current_action(target)) != card.linked_action:
        return {"ok": false, "error": "action liée non en cours sur la cible"}
    return {"ok": true, "error": ""}

# La cible d'une carte adverse est le premier joueur de la TABLE qui n'est pas le
# lanceur (CardResolver.target_id itère sur state.player_order). `get_view` construit
# `opponents` en parcourant ce même player_order, et les dictionnaires Godot gardent
# leur ordre d'insertion : la première clé est donc la bonne cible, sans tri.
#
# Trier serait un contresens — l'ordre de table n'a aucune raison d'être alphabétique.
# La version triée a réellement existé ici et désignait le mauvais joueur dès trois
# participants ; tests/test_card_playability_equivalence.gd garde les deux sens.
static func _target_of(view: Dictionary, card: CardRes) -> Dictionary:
    if card.target == CardRes.Target.SELF:
        return _you(view)
    var opponents: Dictionary = view.get("opponents", {})
    var ids: Array = opponents.keys()
    if ids.is_empty():
        return _you(view)
    return opponents[ids[0]]

static func _current_action(player_view: Dictionary) -> String:
    var timeline: Array = player_view.get("timeline", [])
    var idx: int = int(player_view.get("exec_index", 0))
    if idx >= 0 and idx < timeline.size():
        return String(timeline[idx])
    return ""

static func hand_rows(db: ContentDB, view: Dictionary) -> Array:
    var rows: Array = []
    for card_id in _you(view).get("hand", []):
        if not db.cards.has(card_id):
            continue
        var card: CardRes = db.cards[card_id]
        var verdict := card_playable(view, card)
        rows.append({
            "card_id": card.id,
            "name": card.display_name,
            "playable": bool(verdict["ok"]),
            "reason": String(verdict["error"]),
        })
    return rows

static func ready_button_text(view: Dictionary) -> String:
    return "Annuler prêt" if bool(_you(view).get("ready", false)) else "Je suis prêt"

# --- Constructeurs d'Intentions : les scènes ne manipulent aucun littéral ---
static func add_ingredient(id: String) -> Dictionary:
    return {"type": Intents.ADD_INGREDIENT, "ingredient_id": id}

static func remove_ingredient(index: int) -> Dictionary:
    return {"type": Intents.REMOVE_INGREDIENT, "index": index}

static func add_action(id: String) -> Dictionary:
    return {"type": Intents.ADD_ACTION, "action_id": id}

static func remove_action(index: int) -> Dictionary:
    return {"type": Intents.REMOVE_ACTION, "index": index}

static func play_card(card_id: String) -> Dictionary:
    return {"type": Intents.PLAY_CARD, "card_id": card_id}

static func toggle_ready(view: Dictionary) -> Dictionary:
    return {"type": Intents.SET_READY, "ready": not bool(_you(view).get("ready", false))}
