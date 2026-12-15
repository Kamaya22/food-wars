class_name ScriptedRelay
extends RefCounted

# Un « relais » qui répond, sous la dictée du test (food-wars-036).
#
# Pendant bavard du relais muet (silent_relay.gd) : il ACCEPTE la connexion,
# termine la poignée de main WebSocket côté serveur (`WebSocketPeer.accept_stream`)
# et envoie de vraies trames. `WebSocketPeer` est une classe native dont GDScript
# ne peut surcharger aucune méthode : plutôt qu'un faux peer, c'est donc le vrai
# `WebSocketTransport`, sur un vrai socket, qui reçoit les paquets — et c'est sa
# vraie boucle `poll()` qui les dépile. Aucun code de production n'est remplacé.
#
# Rien ne tourne tout seul : le test fait avancer le relais avec `pump()`, et le
# client avec `WebSocketTransport.poll()`. Un relais par test.

const HOST := "127.0.0.1"

# Messages texte reçus du client, dans l'ordre (la trame de contrôle d'abord).
var received: Array = []

var _server: TCPServer = null
var _ws: WebSocketPeer = null

# Ouvre l'écoute ; rend l'URL à donner à connect_create / connect_join.
func start() -> String:
    _server = TCPServer.new()
    var err := _server.listen(0, HOST)
    assert(err == OK, "ScriptedRelay : écoute impossible sur %s (%s)" % [HOST, error_string(err)])
    return url()

func url() -> String:
    return "ws://%s:%d" % [HOST, _server.get_local_port()]

# Fait avancer le côté relais : accepte le client, poursuit la poignée de main,
# relève les messages reçus et pousse sur le fil ce qui a été envoyé.
func pump() -> void:
    if _server == null:
        return
    if _ws == null and _server.is_connection_available():
        _ws = WebSocketPeer.new()
        _ws.accept_stream(_server.take_connection())
    if _ws == null:
        return
    _ws.poll()
    while _ws.get_available_packet_count() > 0:
        received.append(_ws.get_packet().get_string_from_utf8())

func is_open() -> bool:
    return _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN

# Envoie une trame texte au client, tout de suite poussée sur le fil.
func send(text: String) -> void:
    assert(is_open(), "ScriptedRelay : send() avant l'ouverture")
    _ws.send_text(text)
    _ws.poll()

# Ferme la connexion côté relais (poignée de main de fermeture : continuer à
# appeler pump() pour que le client la voie aboutir).
func hang_up() -> void:
    if _ws != null:
        _ws.close()
        _ws.poll()

func stop() -> void:
    if _ws != null:
        _ws.close()
        _ws = null
    if _server != null:
        _server.stop()
        _server = null
