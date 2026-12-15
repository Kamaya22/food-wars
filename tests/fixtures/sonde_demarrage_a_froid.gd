extends SceneTree

# Sonde de démarrage à froid (vérification de food-wars-025).
#
# Lancée dans un PROCESSUS Godot séparé par tests/test_food_wars_025_verification.gd :
#   godot --headless --path <projet> -s res://tests/fixtures/sonde_demarrage_a_froid.gd
# L'autoload MatchSession y fait son VRAI _ready() — celui d'un clone frais, sans
# aucune injection de contenu —, puis la sonde ouvre la scène de démarrage (le
# lobby), relève son état, presse « Partie locale (sans relais) » comme le ferait
# l'utilisateur du ticket et laisse tourner quelques frames. Elle n'affirme rien :
# elle imprime des lignes « SONDE clé=valeur » que le test relit.

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"
const LOCAL_LABEL := "Partie locale (sans relais)"

var _frame := 0
var _lobby: Control = null
var _ended: Array = []
var _started: Array = []

func _find_button(node: Node, label: String) -> Button:
    for c in node.get_children():
        if c is Button and (c as Button).text == label:
            return c
        var found := _find_button(c, label)
        if found != null:
            return found
    return null

func _process(_delta: float) -> bool:
    _frame += 1
    var ms: Node = root.get_node_or_null("MatchSession")
    if _frame == 2:
        if ms == null:
            print("SONDE autoload=absent")
            quit(2)
            return true
        ms.session_ended.connect(func(r: String): _ended.append(r))
        ms.match_started.connect(func(h: bool): _started.append(h))
        print("SONDE content_ready=%s" % str(ms.content_ready()))
        print("SONDE content_problem=%s" % ms.content_problem())
        _lobby = (load(LOBBY_SCENE) as PackedScene).instantiate()
        root.add_child(_lobby)
        current_scene = _lobby
    elif _frame == 4:
        var btn := _find_button(_lobby, LOCAL_LABEL)
        print("SONDE lobby_status=%s" % _lobby._status.text)
        print("SONDE bouton_local_desactive=%s" % str(btn.disabled))
        # Le geste du ticket : « Partie locale » pressée (le signal que le clic
        # émettrait, même si le bouton est grisé).
        btn.pressed.emit()
        print("SONDE status_apres_clic=%s" % _lobby._status.text)
    elif _frame == 30:
        print("SONDE session_ended=%d" % _ended.size())
        print("SONDE match_started=%d" % _started.size())
        print("SONDE vue_vide=%s" % str(ms.view().is_empty()))
        print("SONDE fin")
        ms.leave()
        quit(0)
    return false
