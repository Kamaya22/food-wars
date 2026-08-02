extends Node

# PAS de `class_name` : Godot 4 refuse qu'une classe globale porte le nom d'un
# autoload. Cet autoload s'appelle MatchSession ; les tests chargent ce script
# par chemin.
#
# Seul fichier de presentation/ autorisé à connaître GameCore, NetSession et les
# transports. Les écrans ne parlent qu'à view() / submit() / db() et aux signaux.

signal room_created(code: String)
signal match_started(is_host: bool)
signal view_updated(view: Dictionary)
signal events_received(events: Array)
signal session_paused(peer_id: String)
signal session_resumed(peer_id: String)
signal session_ended(reason: String)

const DEFAULT_RELAY_URL := "ws://localhost:8080"

var _db: ContentDB = null
var _transport: ITransport = null
var _session: NetSession = null
var _dummy: NetSession = null        # mode local uniquement
var _is_host: bool = false
var _local_id: String = ""
var _time_scale: float = 1.0

func _ready() -> void:
    if _db == null:
        _db = GameContent.load_db()

# Injection de contenu (tests). En jeu, _ready charge le contenu compilé.
func boot(content_db: ContentDB) -> void:
    _db = content_db

func db() -> ContentDB:
    return _db

func local_id() -> String:
    return _local_id

func is_host() -> bool:
    return _is_host

func default_relay_url() -> String:
    return DEFAULT_RELAY_URL

func view() -> Dictionary:
    if _session == null:
        return {}
    if _is_host:
        return _session.host_view()
    return _session.reconciler.current_view()

func submit(intent: Dictionary) -> void:
    if _session == null:
        return
    if _is_host:
        _session.host_apply_local(intent)
    else:
        _session.send_intent(intent)

func leave() -> void:
    # Fermer AVANT de relâcher : InMemoryTransport.pair() construit un cycle de
    # références fort que le comptage de références ne défait pas, et le socket du
    # WebSocketTransport ne doit pas attendre le ramasse-miettes pour tomber.
    if _transport != null:
        _transport.close()
    _session = null
    _dummy = null
    _transport = null
    _is_host = false
    _local_id = ""
    _time_scale = 1.0

# --- Mode local : boucle hôte + invité factice en mémoire ---
# Même NetSession, même Protocol, même Reconciler que le vrai réseau : seul le
# transport change. L'adversaire se déclare prêt et ne fait plus rien.
func start_local(time_scale: float = 1.0, seed_value: int = -1) -> void:
    var s: int = seed_value if seed_value >= 0 else int(randi())
    _time_scale = time_scale
    _is_host = true
    _local_id = "local"
    var p := InMemoryTransport.pair("local", "dummy")
    _transport = p[0]
    var state := GameCore.start_match(_db, _db.match_config, s, ["local", "dummy"])
    _session = NetSession.create_host(_db, state, p[0], "local", ["dummy"])
    _dummy = NetSession.create_guest(_db, p[1], "dummy", "local")
    _wire(_session)
    _dummy.send_intent({"type": Intents.SET_READY, "ready": true})
    match_started.emit(true)

# --- Réseau réel via le relais ---
func create_room(url: String = DEFAULT_RELAY_URL) -> void:
    _open_socket(url, "", true)

func join_room(code: String, url: String = DEFAULT_RELAY_URL) -> void:
    _open_socket(url, code, false)

func _open_socket(url: String, code: String, create: bool) -> void:
    # Table rase : sans cela, la NetSession de la partie précédente continuerait de
    # ticker sur un socket périmé pendant que le nouveau transport est sondé. Le cas
    # est devenu atteignable avec le retour au lobby (food-wars-023 / 024).
    leave()
    var t := WebSocketTransport.new()
    _transport = t
    t.room_created.connect(func(c: String): room_created.emit(c))
    t.relay_error.connect(func(r: String): session_ended.emit("relais : " + r))
    t.room_ready.connect(_on_room_ready)
    if create:
        t.connect_create(url)
    else:
        t.connect_join(url, code)

func _on_room_ready(role: int, seed_value: int, _opponent_id: String) -> void:
    _is_host = role == WebSocketTransport.ROLE_HOST
    if _is_host:
        _local_id = "host"
        var state := GameCore.start_match(_db, _db.match_config, seed_value, ["host", "guest"])
        _session = NetSession.create_host(_db, state, _transport, "host", ["guest"])
    else:
        _local_id = "guest"
        _session = NetSession.create_guest(_db, _transport, "guest", "host")
    _wire(_session)
    match_started.emit(_is_host)

func _wire(s: NetSession) -> void:
    s.events_produced.connect(func(evs: Array): events_received.emit(evs))
    s.session_paused.connect(func(pid: String): session_paused.emit(pid))
    s.session_resumed.connect(func(pid: String): session_resumed.emit(pid))
    s.session_aborted.connect(func(r: String): session_ended.emit(r))

# Seule boucle de frame du projet.
func _process(delta: float) -> void:
    if _transport == null:
        return
    var d: float = delta * _time_scale
    # Le transport est sondé AVANT toute session : c'est lui qui livre room_ready.
    _transport.poll(d)
    if _session == null:
        return
    if _is_host and _session.host_state().phase != GameState.Phase.FINISHED:
        _session.host_tick(d)
    view_updated.emit(view())
