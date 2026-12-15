class_name JudgmentScreen
extends Control

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"

var _outcome: Label
var _lines: Label
var _dishes: ItemList
var _breakdown: ItemList
var _events: ItemList
var _last_signature: String = ""

func _init() -> void:
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    _build()

func _build() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(root)
    _outcome = Label.new()
    _outcome.text = "—"
    root.add_child(_outcome)
    _lines = Label.new()
    root.add_child(_lines)

    # Critère « les deux plats révélés en phase de jugement » (food-wars-023).
    var l1 := Label.new()
    l1.text = "Les deux plats"
    root.add_child(l1)
    _dishes = ItemList.new()
    _dishes.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(_dishes)

    # Critère « détail du score par critère » (food-wars-023).
    var l2 := Label.new()
    l2.text = "Détail du score"
    root.add_child(l2)
    _breakdown = ItemList.new()
    _breakdown.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(_breakdown)

    # Journal des événements du hasard (food-wars-029). Le cœur n'en tire pas en
    # jugement, mais un événement tiré sur le DERNIER tick d'exécution arrive dans
    # la même frame que la bascule : l'écran d'exécution qui l'aurait journalisé
    # est détruit aussitôt. La coquille le remet donc ici — c'est d'ailleurs un
    # fait qui a touché le plat jugé.
    var l3 := Label.new()
    l3.text = "Événements"
    root.add_child(l3)
    _events = ItemList.new()
    _events.custom_minimum_size = Vector2(0, 60)
    root.add_child(_events)

    # Critère « retour au menu / rejouer depuis l'écran de fin » (food-wars-023).
    # Il vit ici, sur l'écran de fin, et non sur le bouton générique « Quitter »
    # de la coquille ajouté en T9 : celui-là sert à abandonner en cours de partie.
    var back := Button.new()
    back.text = "Retour au menu"
    back.pressed.connect(_on_back_pressed)
    root.add_child(back)

func _ready() -> void:
    MatchSession.events_received.connect(show_events)

func show_events(events: Array) -> void:
    for line in ExecutionPresenter.event_lines(events):
        _events.add_item(line)
        _events.ensure_current_is_visible()

func refresh(view: Dictionary) -> void:
    var sig := ViewSignature.of(view)
    if sig == _last_signature:
        return
    _last_signature = sig
    var me := MatchSession.local_id()
    var db := MatchSession.db()
    _outcome.text = JudgmentPresenter.outcome_text(view, me)
    _lines.text = "\n".join(PackedStringArray(JudgmentPresenter.verdict_lines(view, me)))

    _dishes.clear()
    for row in JudgmentPresenter.dish_comparison(view):
        _dishes.add_item("%s — moi %d / adversaire %d" % [
            row["stat"], int(row["mine"]), int(row["theirs"]),
        ])

    _breakdown.clear()
    for row in JudgmentPresenter.score_breakdown(db, view):
        _breakdown.add_item("%s (×%.1f) — moi %.1f / adversaire %.1f" % [
            row["criterion"], float(row["weight"]),
            float(row["mine_points"]), float(row["theirs_points"]),
        ])

func _on_back_pressed() -> void:
    MatchSession.leave()
    get_tree().change_scene_to_file(LOBBY_SCENE)
