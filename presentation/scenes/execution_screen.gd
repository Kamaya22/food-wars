class_name ExecutionScreen
extends Control

# En exécution, le seul geste autorisé par le cœur est PLAY_CARD.

var _progress: ItemList
var _hand: ItemList
var _opponent: Label
var _events: ItemList
var _last_signature: String = ""
var _hand_ids: Array = []

func _init() -> void:
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    _build()

func _build() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(root)

    var columns := HBoxContainer.new()
    columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(columns)

    var left := VBoxContainer.new()
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var l1 := Label.new()
    l1.text = "Ma timeline"
    left.add_child(l1)
    _progress = ItemList.new()
    _progress.size_flags_vertical = Control.SIZE_EXPAND_FILL
    left.add_child(_progress)
    columns.add_child(left)

    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var l2 := Label.new()
    l2.text = "Ma main (double-clic = jouer)"
    right.add_child(l2)
    _hand = ItemList.new()
    _hand.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _hand.item_activated.connect(_on_hand_activated)
    right.add_child(_hand)
    columns.add_child(right)

    _opponent = Label.new()
    root.add_child(_opponent)

    # Critère « événements aléatoires annoncés à l'écran » (food-wars-023).
    # Journal alimenté par le signal `events_received`, PAS par `refresh` : un
    # événement est un fait ponctuel, il n'apparaît pas dans la vue. Si on ne
    # l'attrapait pas au passage, il serait perdu.
    var l3 := Label.new()
    l3.text = "Événements"
    root.add_child(l3)
    _events = ItemList.new()
    _events.custom_minimum_size = Vector2(0, 90)
    root.add_child(_events)

func _ready() -> void:
    MatchSession.events_received.connect(_on_events_received)

func _on_events_received(events: Array) -> void:
    show_events(events)

# Aussi appelé par la coquille, qui remet à l'écran fraîchement monté les
# événements du tick qui l'a monté (food-wars-029).
func show_events(events: Array) -> void:
    for line in ExecutionPresenter.event_lines(events):
        _events.add_item(line)
        _events.ensure_current_is_visible()

func refresh(view: Dictionary) -> void:
    var sig := ViewSignature.of(view)
    if sig == _last_signature:
        return
    _last_signature = sig
    var db := MatchSession.db()

    _progress.clear()
    for row in ExecutionPresenter.timeline_progress(db, view):
        var marker := "…"
        if String(row["state"]) == "done":
            marker = "✔"
        elif String(row["state"]) == "current":
            marker = "▶"
        _progress.add_item("%s %s" % [marker, row["name"]])

    _hand.clear()
    _hand_ids.clear()
    for row in PlanningPresenter.hand_rows(db, view):
        var idx := _hand.add_item(String(row["name"]))
        _hand.set_item_disabled(idx, not bool(row["playable"]))
        if not bool(row["playable"]):
            _hand.set_item_tooltip(idx, String(row["reason"]))
        _hand_ids.append(row["card_id"])

    var lines: Array = []
    for row in ExecutionPresenter.opponent_rows(db, view):
        lines.append("%s — %s | main : %d | plat : %s" % [
            row["id"], row["timeline_text"], int(row["hand_count"]), row["dish_text"],
        ])
    _opponent.text = "\n".join(PackedStringArray(lines))

func _on_hand_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.play_card(String(_hand_ids[index])))
