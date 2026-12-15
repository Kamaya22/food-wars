class_name PairRelay
extends RefCounted

# Un relais à DEUX clients, en GDScript, qui parle le vrai protocole de
# relay/relay.js sur de vrais sockets WebSocket (vérification IVVQ groupée du
# 2026-12-15).
#
# ScriptedRelay (food-wars-036) ne sert qu'un client, sous la dictée du test. Ici,
# un hôte et un invité — deux vrais `WebSocketTransport` portés par deux
# `MatchSession` — se trouvent par un code de room et échangent leurs trames de jeu
# sans que le test ne les touche : `create` → `created`, `join` → `room_ready` aux
# deux, tout le reste relayé tel quel au pair. Aucun code de production n'est
# remplacé.
#
# Volontairement PLUS STRICT que relay/relay.js : le code de `join` est cherché tel
# quel, sans normalisation. Un code saisi en minuscules ne rejoint donc que si le
# CLIENT l'a normalisé (food-wars-026, moitié lobby) ; la moitié relais est
# couverte par relay/relay.test.js et le smoke E2E réel.
#
# Rien ne tourne tout seul : le test fait avancer le relais avec `pump()`.

const HOST := "127.0.0.1"
const CODE := "WOK7"

# Codes reçus dans les trames `join`, tels qu'ils sont arrivés sur le fil.
var join_codes: Array = []
# Trames de jeu relayées, dans l'ordre : [rôle de l'émetteur, texte].
var forwarded: Array = []

var _server: TCPServer = null
var _conns: Array = []        # [{ "ws": WebSocketPeer, "role": String }]
var _rooms: Dictionary = {}   # code -> { "host": WebSocketPeer, "guest": WebSocketPeer }

func start() -> String:
    _server = TCPServer.new()
    var err := _server.listen(0, HOST)
    assert(err == OK, "PairRelay : écoute impossible sur %s (%s)" % [HOST, error_string(err)])
    return url()

func url() -> String:
    return "ws://%s:%d" % [HOST, _server.get_local_port()]

func pump() -> void:
    if _server == null:
        return
    while _server.is_connection_available():
        var ws := WebSocketPeer.new()
        ws.accept_stream(_server.take_connection())
        _conns.append({"ws": ws, "role": ""})
    for c in _conns:
        var ws: WebSocketPeer = c["ws"]
        ws.poll()
        while ws.get_ready_state() == WebSocketPeer.STATE_OPEN and ws.get_available_packet_count() > 0:
            _on_text(c, ws.get_packet().get_string_from_utf8())

func _on_text(c: Dictionary, text: String) -> void:
    var parsed = JSON.parse_string(text)
    if parsed is Dictionary and (parsed as Dictionary).get("t") is String:
        var msg: Dictionary = parsed
        match String(msg["t"]):
            "create":
                _rooms[CODE] = {"host": c["ws"], "guest": null}
                c["role"] = "host"
                _send(c["ws"], {"t": "created", "code": CODE})
            "join":
                var code := String(msg.get("code", ""))
                join_codes.append(code)
                if not _rooms.has(code):
                    _send(c["ws"], {"t": "error", "reason": "unknown_code"})
                    return
                var room: Dictionary = _rooms[code]
                room["guest"] = c["ws"]
                c["role"] = "guest"
                _send(c["ws"], {"t": "room_ready", "role": "guest", "seed": 4242, "opponent_id": "host"})
                _send(room["host"], {"t": "room_ready", "role": "host", "seed": 4242, "opponent_id": "guest"})
        return
    _forward(c, text)

func _forward(c: Dictionary, text: String) -> void:
    forwarded.append([c["role"], text])
    for code in _rooms:
        var room: Dictionary = _rooms[code]
        var to = room["guest"] if c["role"] == "host" else room["host"]
        if to != null and room[c["role"]] == c["ws"]:
            (to as WebSocketPeer).send_text(text)

func _send(ws: WebSocketPeer, obj: Dictionary) -> void:
    ws.send_text(JSON.stringify(obj))

# Le relais tombe : chaque connexion est fermée (poignée de main de fermeture
# poussée sur le fil), puis l'écoute s'arrête.
func stop() -> void:
    for c in _conns:
        (c["ws"] as WebSocketPeer).close()
    for i in range(20):
        for c in _conns:
            (c["ws"] as WebSocketPeer).poll()
        OS.delay_msec(2)
    _conns.clear()
    _rooms.clear()
    if _server != null:
        _server.stop()
        _server = null
