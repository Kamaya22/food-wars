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

# Traduction des raisons de fin remontées par le cœur réseau. Le bandeau garde la
# raison brute (c'est un diagnostic) ; l'écran de fin, lui, parle au joueur.
const END_REASONS := {
    "host_disconnected": "L'hôte a quitté la partie.",
    "peer_lost": "L'adversaire ne s'est pas reconnecté dans la fenêtre de 30 s.",
    "relay_lost": "Connexion au relais perdue.",
}

var _header: Label
var _banner: Label
var _slot: VBoxContainer
var _screen: Control = null
var _screen_phase: int = -1
var _ended: bool = false
# Événements du hasard reçus depuis la dernière vue (food-wars-029). Voir
# `_on_events_received`.
var _pending_events: Array = []

func _ready() -> void:
    _build()
    MatchSession.view_updated.connect(_on_view_updated)
    # La coquille ne porte que l'état du LIEN réseau. Les rejets d'Intention et les
    # événements de jeu appartiennent aux écrans de phase : mélanger les deux ferait
    # clignoter une règle de jeu dans un bandeau de panne. Elle écoute pourtant
    # `events_received`, mais n'en AFFICHE rien : elle ne fait que relayer à l'écran
    # qu'elle monte (food-wars-029).
    MatchSession.events_received.connect(_on_events_received)
    MatchSession.session_paused.connect(_on_session_paused)
    MatchSession.session_resumed.connect(_on_session_resumed)
    MatchSession.session_ended.connect(_on_session_ended)

func is_ended() -> bool:
    return _ended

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

    # Abandon en cours de partie. À ne pas confondre avec le « Retour au menu » de
    # l'écran de jugement et de l'écran de fin, qui closent une partie déjà finie.
    var quit_btn := Button.new()
    quit_btn.text = "Quitter la partie"
    quit_btn.pressed.connect(_on_back_to_lobby)
    box.add_child(quit_btn)

func _on_view_updated(view: Dictionary) -> void:
    # La session morte, `_process` continue d'émettre des vues : sans ce verrou,
    # l'écran de fin serait remplacé par l'écran de phase à la frame suivante, et
    # le joueur se retrouverait devant une partie d'apparence vivante mais morte.
    if _ended:
        return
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
        if _screen != null and _screen.has_method("show_events"):
            _screen.show_events(_pending_events)
    _pending_events = []
    if _screen != null and _screen.has_method("refresh"):
        _screen.refresh(view)

# Un événement est émis AVANT la vue du même tick, des deux côtés de la couture
# (hôte : `_broadcast` puis `view_updated` ; invité : trame d'événements puis
# snapshot). Sur le tick qui change de phase, il tombe donc dans l'écran que la
# vue va détruire : affiché zéro frame. La coquille garde les `event_fired` reçus
# depuis la dernière vue et les remet à l'écran qu'elle vient de monter ; sans
# bascule, l'écran en place les a déjà affichés et on les oublie. Seul le hasard
# est relayé : rejouer un refus d'Intention sur un nouvel écran serait faux.
func _on_events_received(events: Array) -> void:
    if _ended:
        return
    for e in events:
        if String(e.get("type", "")) == "event_fired":
            _pending_events.append(e)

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

# --- État du lien réseau ---

func _on_session_paused(peer_id: String) -> void:
    # Transitoire : l'écran de la phase reste en place, sinon la reprise n'aurait
    # plus rien à reprendre.
    _banner.text = "%s s'est déconnecté — 30 s pour revenir…" % peer_id

func _on_session_resumed(peer_id: String) -> void:
    _banner.text = "%s est de retour." % peer_id

# TERMINAL. `host_left` et `room_closed` arrivent ici après avoir traversé la
# couche réseau, dont la coquille ne connaît que les signaux : la partie ne
# reprendra pas, et le joueur doit le lire quelque part — un bandeau au-dessus d'un
# plateau encore vivant ne suffit pas.
# (Ne nommer ici aucun type du moteur : le garde de frontière le remonterait.)
func _on_session_ended(reason: String) -> void:
    if _ended:
        return
    _ended = true
    _banner.text = "Partie interrompue : %s" % reason
    _header.text = "PARTIE INTERROMPUE"
    _screen_phase = -1
    _swap_screen(_end_screen(reason))

func _end_screen(reason: String) -> Control:
    var screen := VBoxContainer.new()
    screen.size_flags_vertical = Control.SIZE_EXPAND_FILL

    # Pas de titre ici : l'en-tête de la coquille dit déjà « PARTIE INTERROMPUE »
    # et le bandeau porte la raison brute. Observé au rendu, un troisième rappel
    # empilait trois fois la même phrase.
    var cause := Label.new()
    cause.text = String(END_REASONS.get(reason, "Lien perdu : %s" % reason))
    screen.add_child(cause)

    var back := Button.new()
    back.text = "Retour au menu"
    back.pressed.connect(_on_back_to_lobby)
    screen.add_child(back)
    return screen

func _on_back_to_lobby() -> void:
    MatchSession.leave()
    get_tree().change_scene_to_file(LOBBY_SCENE)
