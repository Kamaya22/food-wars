extends Control

# Grey-box : toute la hiérarchie de Control est construite en code. Le .tscn ne
# contient qu'un nœud racine portant ce script.

const MATCH_SCENE := "res://presentation/scenes/match.tscn"

var _url_input: LineEdit
var _code_input: LineEdit
var _status: Label
var _game_buttons: Array[Button] = []

func _ready() -> void:
    _build()
    _show_content_state()
    MatchSession.room_created.connect(_on_room_created)
    MatchSession.match_started.connect(_on_match_started)
    MatchSession.session_ended.connect(_on_session_ended)

func _build() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    # Un CenterContainer plutôt que PRESET_CENTER sur le bloc : le preset fige des
    # offsets à partir de la taille COURANTE, qui est encore nulle au moment du
    # _build(). Le bloc posait donc son coin supérieur gauche au centre au lieu d'y
    # poser son centre — décalé d'une demi-taille. Le conteneur, lui, recalcule à
    # chaque passe de mise en page, quand les enfants ont enfin une taille.
    var center := CenterContainer.new()
    center.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var box := VBoxContainer.new()
    box.custom_minimum_size = Vector2(420, 0)
    center.add_child(box)

    var title := Label.new()
    title.text = "FOOD WARS"
    box.add_child(title)

    var local_btn := Button.new()
    local_btn.text = "Partie locale (sans relais)"
    local_btn.pressed.connect(_on_local_pressed)
    box.add_child(local_btn)
    _game_buttons.append(local_btn)

    var url_row := HBoxContainer.new()
    var url_label := Label.new()
    url_label.text = "Relais :"
    _url_input = LineEdit.new()
    _url_input.text = MatchSession.default_relay_url()
    _url_input.custom_minimum_size = Vector2(240, 0)
    url_row.add_child(url_label)
    url_row.add_child(_url_input)
    box.add_child(url_row)

    var create_btn := Button.new()
    create_btn.text = "Créer une room"
    create_btn.pressed.connect(_on_create_pressed)
    box.add_child(create_btn)
    _game_buttons.append(create_btn)

    var join_row := HBoxContainer.new()
    _code_input = LineEdit.new()
    _code_input.placeholder_text = "CODE"
    _code_input.custom_minimum_size = Vector2(120, 0)
    var join_btn := Button.new()
    join_btn.text = "Rejoindre"
    join_btn.pressed.connect(_on_join_pressed)
    join_row.add_child(_code_input)
    join_row.add_child(join_btn)
    box.add_child(join_row)
    _game_buttons.append(join_btn)

    _status = Label.new()
    _status.text = ""
    box.add_child(_status)

# Clone frais : content/compiled/ est gitignoré. Plutôt qu'un lobby normal dont
# chaque bouton mène à une partie impossible, on le dit tout de suite (food-wars-025).
# « introuvable » seulement si le contenu manque ; un fichier trouvé mais
# illisible ou invalide est « injouable » (food-wars-034).
func _show_content_state() -> void:
    var problem: String = MatchSession.content_problem()
    if problem == "":
        return
    var prefix := "Contenu introuvable" if MatchSession.content_missing() else "Contenu injouable"
    _status.text = "%s : %s" % [prefix, problem]
    for b in _game_buttons:
        b.disabled = true

func _on_local_pressed() -> void:
    # time_scale 6 : une partie de démonstration en ~1 min au lieu de 6,5.
    _status.text = "Partie locale…"
    MatchSession.start_local(6.0)

func _on_create_pressed() -> void:
    _status.text = "Connexion au relais…"
    MatchSession.create_room(_url_input.text)

func _on_join_pressed() -> void:
    _status.text = "Connexion au relais…"
    # Le relais ne génère que des codes en majuscules ; un code dicté à l'oral est
    # souvent tapé en minuscules (food-wars-026).
    MatchSession.join_room(_code_input.text.strip_edges().to_upper(), _url_input.text)

func _on_room_created(code: String) -> void:
    _status.text = "Code de room : %s — en attente de l'adversaire" % code

func _on_match_started(is_host: bool) -> void:
    _status.text = "Match démarré (%s)" % ("hôte" if is_host else "invité")
    get_tree().change_scene_to_file(MATCH_SCENE)

func _on_session_ended(reason: String) -> void:
    _status.text = "Session terminée : %s" % reason
