class_name SilentRelay
extends RefCounted

# Un « relais » qui ne répond jamais (food-wars-033).
#
# Les tests réseau de la présentation ouvrent une vraie session, injectent la
# trame `room_ready` à la main dans `WebSocketTransport._dispatch()`, puis font
# tourner `MatchSession._process()` — qui SONDE le socket. Pointé vers un port
# fermé (`ws://127.0.0.1:9`), ce socket se ferme au rythme du système : tout de
# suite sous Linux (refus immédiat → `peer_disconnected` → `session_ended`),
# après plusieurs secondes de nouvelles tentatives TCP sous Windows. Les tests de
# pause et de verrou ne mesuraient alors que la vitesse du refus.
#
# Ce relais écoute sur 127.0.0.1 (port choisi par le système) et n'accepte jamais
# la connexion : le noyau termine la poignée de main TCP et garde la connexion
# dans sa file d'attente, la requête de mise à niveau WebSocket reste sans
# réponse, et le `WebSocketPeer` reste en `STATE_CONNECTING` tant que le relais
# vit — sur tous les systèmes. Le socket du test devient ce que le banc
# supposait déjà : présent, inerte, et entièrement à la main du test. Aucun code
# de production n'est remplacé : c'est le vrai `WebSocketTransport` qui est sondé.
#
# Un relais par test (before_each / after_each) : la file d'attente du serveur
# est courte et les connexions jamais acceptées l'occupent jusqu'à `stop()`.

const HOST := "127.0.0.1"

var _server: TCPServer = null

# Ouvre l'écoute ; rend l'URL à donner à create_room / join_room.
func start() -> String:
    _server = TCPServer.new()
    var err := _server.listen(0, HOST)
    assert(err == OK, "SilentRelay : écoute impossible sur %s (%s)" % [HOST, error_string(err)])
    return url()

func url() -> String:
    return "ws://%s:%d" % [HOST, _server.get_local_port()]

# Vrai dès qu'un client a établi la connexion TCP (sans qu'elle soit acceptée) :
# prouve que le socket du test a bien atteint CE relais.
func has_pending_client() -> bool:
    return _server != null and _server.is_connection_available()

# Fermer APRÈS `MatchSession.leave()` : la fermeture du relais ferait tomber le
# socket client, ce qui est justement l'événement que ce relais doit retenir.
func stop() -> void:
    if _server != null:
        _server.stop()
        _server = null
