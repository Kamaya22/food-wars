class_name InMemoryTransport
extends ITransport

var local_id: String = ""
var _peers: Dictionary = {}   # peer_id -> InMemoryTransport

# Crée deux transports déjà reliés. Index 0 = hôte, 1 = invité.
static func pair(host_id: String, guest_id: String) -> Array:
    var a := InMemoryTransport.new()
    a.local_id = host_id
    var b := InMemoryTransport.new()
    b.local_id = guest_id
    a._peers[guest_id] = b
    b._peers[host_id] = a
    return [a, b]

func send(peer_id: String, msg: Dictionary) -> void:
    var target: InMemoryTransport = _peers.get(peer_id, null)
    if target == null:
        return
    target.message_received.emit(local_id, msg)

func announce_connected() -> void:
    for pid in _peers.keys():
        peer_connected.emit(pid)

func drop() -> void:
    for pid in _peers.keys():
        var other: InMemoryTransport = _peers[pid]
        other.peer_disconnected.emit(local_id)
        other._peers.erase(local_id)
    _peers.clear()

# `pair()` construit un cycle de références FORT : a._peers[guest] = b et
# b._peers[host] = a. Le comptage de références de Godot ne sait pas le défaire,
# donc sans fermeture explicite chaque partie locale fuit ses deux transports et
# les deux NetSession qui les tiennent (« ObjectDB instances leaked at exit »).
# Contrairement à `drop()`, close() ne prévient personne : ce n'est pas une
# déconnexion à porter à la connaissance du jeu, c'est la fin de la partie.
func close() -> void:
    for pid in _peers.keys():
        var other: InMemoryTransport = _peers[pid]
        other._peers.erase(local_id)
    _peers.clear()

# Helpers de test : simulent une suspension/reprise de pair (fenêtre de reconnexion).
func emit_suspended(peer_id: String) -> void:
    peer_suspended.emit(peer_id)

func emit_resumed(peer_id: String) -> void:
    peer_resumed.emit(peer_id)

# Helper de test : simule la perte de notre propre lien (food-wars-035). `drop()`
# reste le départ du PAIR, annoncé à l'autre bout ; ceci n'annonce rien au pair.
func emit_transport_lost() -> void:
    transport_lost.emit()
