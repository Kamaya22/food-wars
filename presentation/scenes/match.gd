extends Control

# Coquille de match : en-tête (phase + minuteur), bandeau d'état, et un
# emplacement dans lequel on échange l'écran de la phase courante. Aucune règle
# de jeu ici — uniquement de l'aiguillage.

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"

const PHASE_NAMES := {
    GameState.Phase.PLANNING: "PLANNING",
    GameState.Phase.EXECUTION: "EXÉCUTION",
    GameState.Phase.JUDGMENT: "JUGEMENT",
    GameState.Phase.FINISHED: "TERMINÉ",
}

var _header: Label
var _banner: Label
var _slot: VBoxContainer
var _screen: Control = null
var _screen_phase: int = -1

func _ready() -> void:
    _build()
    MatchSession.view_updated.connect(_on_view_updated)

func _build() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    var box := VBoxContainer.new()
    box.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(box)

    _header = Label.new()
    _header.text = "—"
    box.add_child(_header)

    _banner = Label.new()
    _banner.text = ""
    box.add_child(_banner)

    _slot = VBoxContainer.new()
    _slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(_slot)

func _on_view_updated(view: Dictionary) -> void:
    if view.is_empty():
        return
    var phase: int = int(view.get("phase", GameState.Phase.PLANNING))
    _header.text = "%s — %d s" % [
        String(PHASE_NAMES.get(phase, "?")),
        int(ceil(float(view.get("phase_time_left", 0.0)))),
    ]
    if phase != _screen_phase:
        _screen_phase = phase
        _swap_screen(_screen_for(phase))
    if _screen != null and _screen.has_method("refresh"):
        _screen.refresh(view)

# FINISHED réutilise l'écran de jugement : le verdict reste lisible après la fin du
# minuteur, et c'est là que vit le bouton « Retour au menu ».
func _screen_for(phase: int) -> Control:
    match phase:
        GameState.Phase.PLANNING:
            return PlanningScreen.new()
        GameState.Phase.EXECUTION:
            return ExecutionScreen.new()
        GameState.Phase.JUDGMENT, GameState.Phase.FINISHED:
            return JudgmentScreen.new()
        _:
            return null

func _swap_screen(screen: Control) -> void:
    if _screen != null:
        _slot.remove_child(_screen)
        _screen.queue_free()
    _screen = screen
    if _screen != null:
        _slot.add_child(_screen)
