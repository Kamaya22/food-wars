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
# Raison émise par session_ended quand on refuse de démarrer faute de contenu.
const CONTENT_MISSING_REASON := "contenu absent"
const BUILD_CONTENT_HINT := GameContent.BUILD_HINT

var _db: ContentDB = null
# Erreurs du chargement depuis fichier, rattachées à la ContentDB qu'il a produite.
# Sans elles, l'information « injouable » se perdait entre GameContent et l'écran
# (food-wars-025). Rattachées à l'objet, et non à la session : réinjecter cette
# même db par boot() (ce que font les suites de tests en after_all) rend aussi
# son diagnostic.
var _loaded_db: ContentDB = null
var _load_problem: String = ""
var _load_failure: int = ContentLoader.Failure.NONE
var _transport: ITransport = null
var _session: NetSession = null
var _dummy: NetSession = null        # mode local uniquement
var _is_host: bool = false
var _local_id: String = ""
var _time_scale: float = 1.0

func _ready() -> void:
    if _db == null:
        boot_from_file(GameContent.CONTENT_PATH)

# Injection de contenu (tests). En jeu, _ready charge le contenu compilé.
func boot(content_db: ContentDB) -> void:
    _db = content_db

# Chargement depuis un fichier compilé, en conservant la raison d'un échec.
func boot_from_file(path: String) -> void:
    var res := GameContent.load_result(path)
    _db = res.db
    _loaded_db = res.db
    _load_problem = "" if res.ok else "; ".join(res.errors)
    _load_failure = res.failure

func db() -> ContentDB:
    return _db

# Une partie ne peut démarrer que sur un contenu chargé sans erreur et portant un
# match_config. GameCore est pur et non défensif : la garde vit ici, pas dans core/.
func content_ready() -> bool:
    return _db != null and _db.match_config != null and _load_errors() == ""

func _load_errors() -> String:
    return _load_problem if _db == _loaded_db else ""

func _load_failure_kind() -> int:
    return _load_failure if _db == _loaded_db else ContentLoader.Failure.NONE

# Vrai si le contenu manque (fichier absent, ou db injectée sans rien de chargé),
# faux s'il a été trouvé mais est inutilisable (illisible, corrompu, invalide).
# Le lobby en tire son préfixe sans analyser le texte (food-wars-034).
func content_missing() -> bool:
    if content_ready():
        return false
    var kind := _load_failure_kind()
    return kind == ContentLoader.Failure.MISSING or kind == ContentLoader.Failure.NONE

# Diagnostic lisible par un humain ; "" si le contenu est jouable.
func content_problem() -> String:
    if content_ready():
        return ""
    var detail := _load_errors()
    if detail == "":
        detail = "aucune configuration de match (match_config) chargée"
    return "%s — %s" % [detail, GameContent.remedy(_load_failure_kind())]

# Refus propre : rien n'est démarré, le lobby affiche la raison via session_ended.
func _refuse_without_content() -> bool:
    if content_ready():
        return false
    leave()
    session_ended.emit("%s : %s" % [CONTENT_MISSING_REASON, content_problem()])
    return true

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
    # Table rase, comme _open_socket() : la paire InMemoryTransport d'une partie
    # locale précédente forme un cycle de références fort que seul close() défait,
    # et le socket d'une partie relais doit être fermé, pas seulement oublié. Sans
    # cela, deux « Partie locale » dans la même frame (double-clic : le changement
    # de scène est différé) fuyaient la première paire (food-wars-031). leave()
    # n'émet rien : l'UI ne prend pas le remplacement pour une fin de partie. En
    # tête, AVANT la garde de contenu, pour que le refus parte lui aussi d'un état
    # propre — ce que la garde refait d'elle-même, sans second session_ended.
    leave()
    if _refuse_without_content():
        return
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
    # Inutile d'occuper une room du relais (et de faire attendre un pair) pour
    # une partie qu'on ne pourra pas démarrer.
    if _refuse_without_content():
        return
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
    # Garde propre à ce chemin : le contenu a pu changer depuis l'ouverture du
    # socket. Les deux rôles refusent — un invité sans contenu n'a rien à afficher.
    # leave() ferme le socket : le pair reçoit la fin de session du relais.
    if _refuse_without_content():
        return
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
