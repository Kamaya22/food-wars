class_name WebSocketTransport
extends ITransport

signal room_created(code: String)
signal room_ready(role: int, seed_value: int, opponent_id: String)
signal relay_error(reason: String)

const ROLE_HOST := 0
const ROLE_GUEST := 1

var role: int = -1
var seed_value: int = 0
var opponent_id: String = ""

var _peer: WebSocketPeer = null
var _url: String = ""
var _pending_control: Dictionary = {}
var _control_sent: bool = false
var _ready: bool = false

func connect_create(url: String) -> void:
    _pending_control = {"t": "create"}
    _open(url)

func connect_join(url: String, code: String) -> void:
    _pending_control = {"t": "join", "code": code}
    _open(url)

func _open(url: String) -> void:
    _url = url
    _peer = WebSocketPeer.new()
    _peer.connect_to_url(_url)
    _control_sent = false
    _ready = false

func send(_peer_id: String, msg: Dictionary) -> void:
    # Le socket doit être OUVERT, pas seulement exister : `send_text()` sur un peer
    # en cours de connexion ou déjà fermé fait crier le moteur à chaque appel. Cas
    # atteignable en jeu — l'hôte continue de ticker et de diffuser pendant la
    # frame où le socket vient de tomber, avant que `poll()` ne l'ait constaté.
    if _peer == null or _peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
        return
    _peer.send_text(Protocol.serialize(msg))

# Fermeture explicite, plutôt que de s'en remettre à la destruction du
# WebSocketPeer quand sa dernière référence tombe : le moment où cela se produit
# n'appartient pas à l'appelant.
func close() -> void:
    if _peer == null:
        return
    _peer.close()
    _peer = null
    _control_sent = false
    _ready = false

func poll(_delta: float) -> void:
    if _peer == null:
        return
    # Réentrance (food-wars-036) : chaque `_dispatch` émet ses signaux de manière
    # synchrone, et un handler peut fermer ce transport — voire le rouvrir sur un
    # autre socket. On ne travaille donc que sur le socket sondé, et on s'arrête
    # dès que `_peer` n'est plus lui.
    var peer := _peer
    peer.poll()
    var state := peer.get_ready_state()
    if state == WebSocketPeer.STATE_OPEN:
        if not _control_sent and not _pending_control.is_empty():
            peer.send_text(JSON.stringify(_pending_control))
            _control_sent = true
        while _peer == peer and peer.get_available_packet_count() > 0:
            _dispatch(peer.get_packet().get_string_from_utf8())
    elif state == WebSocketPeer.STATE_CLOSED:
        # C'est NOTRE socket qui est tombé, pas l'adversaire qui est parti : le
        # départ de l'adversaire, c'est le relais qui l'annonce (`host_left`,
        # `room_closed`). Le confondre affichait une fenêtre de 30 s qui n'avait
        # jamais eu lieu (food-wars-035).
        if _ready:
            transport_lost.emit()
        # Le handler a pu fermer puis rouvrir : ne pas effacer le nouveau socket.
        if _peer == peer:
            _peer = null

# Traite un message texte reçu (contrôle relais OU message de jeu). Testable sans socket.
func _dispatch(text: String) -> void:
    var msg := Protocol.deserialize(text)
    if msg.is_empty():
        return
    if msg.has("t"):
        _dispatch_control(msg)
    else:
        message_received.emit(opponent_id, msg)

func _dispatch_control(msg: Dictionary) -> void:
    match String(msg.get("t", "")):
        "created":
            room_created.emit(String(msg.get("code", "")))
        "room_ready":
            role = ROLE_HOST if String(msg.get("role", "")) == "host" else ROLE_GUEST
            seed_value = int(msg.get("seed", 0))
            opponent_id = String(msg.get("opponent_id", ""))
            _ready = true
            room_ready.emit(role, seed_value, opponent_id)
            # Un handler de room_ready a pu fermer le transport (refus faute de
            # contenu, food-wars-036) : plus d'adversaire à annoncer.
            if not _ready:
                return
            peer_connected.emit(opponent_id)
        "peer_left":
            peer_suspended.emit(opponent_id)
        "peer_rejoined":
            peer_resumed.emit(opponent_id)
        "host_left", "room_closed":
            peer_disconnected.emit(opponent_id)
        "error":
            relay_error.emit(String(msg.get("reason", "")))
