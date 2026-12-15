class_name PlanningScreen
extends Control

# Câblage seul : aucun nom de champ de vue, aucun littéral d'intent. Tout passe
# par PlanningPresenter.

var _budget: Label
var _catalog: ItemList
var _chosen: ItemList
var _actions: ItemList
var _timeline: ItemList
var _hand: ItemList
var _dish: Label
var _ready_btn: Button
var _rejection: Label
var _events: ItemList
# Péremption locale du refus (food-wars-027) : signature de la vue au moment du
# refus, et nombre de refus consécutifs au même motif.
var _rejection_signature: String = ""
var _rejection_reason: String = ""
var _rejection_count: int = 0

var _last_signature: String = ""
var _view: Dictionary = {}
var _catalog_ids: Array = []
var _action_ids: Array = []
var _hand_ids: Array = []

func _init() -> void:
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    _build()

func _build() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(root)

    _budget = Label.new()
    root.add_child(_budget)

    # Critère « Intention refusée par l'hôte = retour visuel » (food-wars-022).
    # C'est un retour de RÈGLE, pas une panne réseau : il appartient à l'écran où
    # le geste a été fait, pas au bandeau réseau de la coquille (T9). Un rejet est
    # un événement ponctuel, absent de la vue — d'où l'écoute de `events_received`
    # plutôt qu'une lecture dans `refresh`.
    # Limitation assumée (§8 de la spec) : le cœur ne nomme pas l'auteur du rejet
    # et `_broadcast` l'envoie aux deux pairs, donc le message peut s'afficher chez
    # l'adversaire. Le corriger demanderait un adressage par destinataire dans
    # `Protocol`.
    # Péremption (food-wars-027) : le message s'efface au premier `refresh` dont la
    # signature diffère de celle relevée au moment du refus — l'état a avancé, le
    # reproche est périmé. Pas de minuterie : rien ne dépend du temps réel.
    _rejection = Label.new()
    root.add_child(_rejection)

    var columns := HBoxContainer.new()
    columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(columns)

    _catalog = _titled_list(columns, "Ingrédients disponibles")
    _catalog.item_activated.connect(_on_catalog_activated)
    _chosen = _titled_list(columns, "Mon panier (double-clic = retirer)")
    _chosen.item_activated.connect(_on_chosen_activated)
    _actions = _titled_list(columns, "Actions disponibles")
    _actions.item_activated.connect(_on_action_activated)
    _timeline = _titled_list(columns, "Ma timeline (double-clic = retirer)")
    _timeline.item_activated.connect(_on_timeline_activated)
    _hand = _titled_list(columns, "Ma main (double-clic = jouer)")
    _hand.item_activated.connect(_on_hand_activated)

    _dish = Label.new()
    root.add_child(_dish)

    # Journal des événements du hasard (food-wars-029). Le cœur tire aussi des
    # événements en PLANNING (`trigger_window: planning`) et leurs effets touchent
    # le plat : sans ce journal, `_dish` changeait sans motif affiché. Même ligne
    # « ⚡ … » que l'écran d'exécution, produite par ExecutionPresenter.event_lines.
    var l_events := Label.new()
    l_events.text = "Événements"
    root.add_child(l_events)
    _events = ItemList.new()
    _events.custom_minimum_size = Vector2(0, 60)
    root.add_child(_events)

    _ready_btn = Button.new()
    _ready_btn.text = "Je suis prêt"
    _ready_btn.pressed.connect(_on_ready_pressed)
    root.add_child(_ready_btn)

func _ready() -> void:
    MatchSession.events_received.connect(_on_events_received)

func _on_events_received(events: Array) -> void:
    show_events(events)
    for e in events:
        if String(e.get("type", "")) == "intent_rejected":
            _show_rejection(String(e.get("reason", "")))
            return

# Point d'entrée commun aux trois écrans de phase : la coquille y remet les
# événements tirés sur le tick qui a monté cet écran (food-wars-029).
func show_events(events: Array) -> void:
    for line in ExecutionPresenter.event_lines(events):
        _events.add_item(line)
        _events.ensure_current_is_visible()

# Un second refus au même motif, le premier encore affiché, doit CHANGER l'écran :
# sans compteur, le joueur ne saurait pas que son nouveau geste a été refusé.
func _show_rejection(reason: String) -> void:
    if _rejection.text != "" and reason == _rejection_reason:
        _rejection_count += 1
    else:
        _rejection_reason = reason
        _rejection_count = 1
    # Signature de l'état AU MOMENT du refus, lue dans la session et non dans
    # `_last_signature` : une action valide pas encore redessinée (même frame) ne
    # doit pas effacer un refus qui lui est postérieur. Chez l'invité, les
    # événements précèdent le snapshot du même tick : `view()` est donc bien l'état
    # sur lequel le refus a été prononcé.
    _rejection_signature = ViewSignature.of(MatchSession.view())
    var text := "Action refusée : %s" % reason
    if _rejection_count > 1:
        text += " (×%d)" % _rejection_count
    _rejection.text = text

func _clear_rejection() -> void:
    _rejection.text = ""
    _rejection_reason = ""
    _rejection_count = 0
    _rejection_signature = ""

func _titled_list(parent: Control, title: String) -> ItemList:
    var col := VBoxContainer.new()
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var label := Label.new()
    label.text = title
    col.add_child(label)
    var list := ItemList.new()
    list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    col.add_child(list)
    parent.add_child(col)
    return list

func refresh(view: Dictionary) -> void:
    _view = view
    var sig := ViewSignature.of(view)
    # Avant le court-circuit : ce qui compte est l'écart avec l'état du refus, pas
    # avec le dernier état dessiné.
    if _rejection.text != "" and sig != _rejection_signature:
        _clear_rejection()
    if sig == _last_signature:
        return
    _last_signature = sig
    var db := MatchSession.db()

    _budget.text = PlanningPresenter.budget_text(view)
    _ready_btn.text = PlanningPresenter.ready_button_text(view)

    _catalog.clear()
    _catalog_ids.clear()
    for row in PlanningPresenter.ingredient_catalog(db, view):
        var idx := _catalog.add_item("%s (%d)" % [row["name"], row["cost"]])
        _catalog.set_item_disabled(idx, not bool(row["affordable"]))
        _catalog_ids.append(row["id"])

    _chosen.clear()
    for row in PlanningPresenter.chosen_ingredients(db, view):
        _chosen.add_item("%s (%d)" % [row["name"], row["cost"]])

    _actions.clear()
    _action_ids.clear()
    for row in PlanningPresenter.action_catalog(db, view):
        var aidx := _actions.add_item(String(row["name"]))
        _actions.set_item_disabled(aidx, not bool(row["addable"]))
        _action_ids.append(row["id"])

    _timeline.clear()
    for row in PlanningPresenter.timeline_rows(db, view):
        _timeline.add_item("%d. %s" % [int(row["index"]) + 1, row["name"]])

    _hand.clear()
    _hand_ids.clear()
    for row in PlanningPresenter.hand_rows(db, view):
        var hidx := _hand.add_item(String(row["name"]))
        _hand.set_item_disabled(hidx, not bool(row["playable"]))
        if not bool(row["playable"]):
            _hand.set_item_tooltip(hidx, String(row["reason"]))
        _hand_ids.append(row["card_id"])

    var stats: Array = []
    for row in PlanningPresenter.dish_rows(view):
        stats.append("%s %d" % [row["key"], row["value"]])
    _dish.text = "Plat : " + "  ".join(PackedStringArray(stats))

func _on_catalog_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.add_ingredient(String(_catalog_ids[index])))

func _on_chosen_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.remove_ingredient(index))

func _on_action_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.add_action(String(_action_ids[index])))

func _on_timeline_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.remove_action(index))

func _on_hand_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.play_card(String(_hand_ids[index])))

func _on_ready_pressed() -> void:
    MatchSession.submit(PlanningPresenter.toggle_ready(_view))
