class_name ContentLoader
extends RefCounted

# Nature d'un échec de chargement, en donnée et non en texte : l'écran choisit son
# libellé et le remède sans analyser les messages (food-wars-034).
#   MISSING    : aucun fichier à ce chemin ;
#   UNREADABLE : fichier présent mais impossible à ouvrir (droits, verrou…) ;
#   INVALID    : fichier lu, mais JSON mal formé ou contenu qui échoue à la validation.
enum Failure { NONE, MISSING, UNREADABLE, INVALID }

class LoadResult:
    var ok: bool = false
    var failure: int = Failure.NONE
    var db: ContentDB = null
    var errors: PackedStringArray = PackedStringArray()

static func load_from_json_file(path: String) -> LoadResult:
    if not FileAccess.file_exists(path):
        return _failed(Failure.MISSING, "fichier introuvable : %s" % path)
    # FileAccess.open plutôt que get_file_as_string : ce dernier rend "" sur une
    # ouverture ratée, que le parseur rapportait ensuite comme « JSON invalide ».
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return _failed(Failure.UNREADABLE, "lecture impossible : %s (%s)"
            % [path, error_string(FileAccess.get_open_error())])
    var text := file.get_as_text()
    file.close()
    var json := JSON.new()
    var parse_err := json.parse(text)
    var parsed = json.get_data() if parse_err == OK else null
    if parse_err != OK or typeof(parsed) != TYPE_DICTIONARY:
        return _failed(Failure.INVALID, "JSON invalide dans : %s" % path)
    return load_from_dict(parsed)

static func _failed(failure: int, error: String) -> LoadResult:
    var r := LoadResult.new()
    r.db = ContentDB.new()
    r.failure = failure
    r.errors.append(error)
    return r

static func load_from_dict(raw: Dictionary) -> LoadResult:
    var result := LoadResult.new()
    var db := ContentDB.new()
    var errors := PackedStringArray()

    _load_list(raw.get("ingredients", []), db.ingredients,
        func(d): return IngredientRes.from_dict(d), "ingredient", errors)
    _load_list(raw.get("actions", []), db.actions,
        func(d): return ActionRes.from_dict(d), "action", errors)
    _load_list(raw.get("cards", []), db.cards,
        func(d): return CardRes.from_dict(d), "card", errors)
    _load_list(raw.get("events", []), db.events,
        func(d): return EventRes.from_dict(d), "event", errors)
    _load_list(raw.get("criteria", []), db.criteria,
        func(d): return CriterionRes.from_dict(d), "criterion", errors)

    if raw.has("match_config"):
        if typeof(raw["match_config"]) != TYPE_DICTIONARY:
            errors.append("match_config invalide : doit etre un objet")
        else:
            db.match_config = MatchConfigRes.from_dict(raw["match_config"])
    else:
        errors.append("match_config manquant")

    _validate(db, errors)

    result.db = db
    result.errors = errors
    result.ok = errors.is_empty()
    result.failure = Failure.NONE if result.ok else Failure.INVALID
    return result

static func _load_list(items: Array, out: Dictionary, factory: Callable, kind: String, errors: PackedStringArray) -> void:
    for d in items:
        if typeof(d) != TYPE_DICTIONARY:
            errors.append("%s : entree invalide (attendu un objet, recu %s)" % [kind, str(d)])
            continue
        var id := String(d.get("id", ""))
        if id == "":
            errors.append("%s sans id" % kind)
            continue
        if out.has(id):
            errors.append("%s : id dupliqué '%s'" % [kind, id])
            continue
        out[id] = factory.call(d)

static func _validate(db: ContentDB, errors: PackedStringArray) -> void:
    # Coût des ingrédients >= 0
    for id in db.ingredients:
        var ing: IngredientRes = db.ingredients[id]
        if ing.cost < 0:
            errors.append("ingredient '%s' : cost negatif (%d)" % [id, ing.cost])

    # Cartes contextuelles : linked_action doit exister
    for id in db.cards:
        var c: CardRes = db.cards[id]
        if c.type == CardRes.Type.CONTEXTUAL:
            if c.linked_action == "" or not db.actions.has(c.linked_action):
                errors.append("card '%s' : linked_action '%s' introuvable" % [id, c.linked_action])

    # Fenêtre de déclenchement des événements
    var valid_windows := ["planning", "execution", "judgment"]
    for id in db.events:
        var e: EventRes = db.events[id]
        if not valid_windows.has(e.trigger_window):
            errors.append("event '%s' : trigger_window invalide '%s'" % [id, e.trigger_window])

    # deck_size.min <= nombre de cartes définies
    if db.match_config != null:
        if db.match_config.deck_size_min > db.cards.size():
            errors.append("match_config : deck_size.min (%d) > cartes definies (%d)" % [db.match_config.deck_size_min, db.cards.size()])
        if db.match_config.event_frequency_window_sec <= 0:
            errors.append("match_config : event_frequency_window_sec doit etre positif (%d)" % db.match_config.event_frequency_window_sec)
