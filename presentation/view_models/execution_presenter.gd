class_name ExecutionPresenter
extends RefCounted

# La vue publique d'un adversaire contient ingredients, timeline, ready, exec_index,
# dish, hand_count, deck_count — jamais sa main. L'anti-triche est porté par le cœur,
# dans get_view : la présentation n'a rien à filtrer.
# (Ne pas nommer ici le type du moteur : le grep de frontière de T9 remonterait ce
# fichier en plus de match_session.gd, sur une simple mention en commentaire.)

static func timeline_progress(db: ContentDB, view: Dictionary) -> Array:
    var you: Dictionary = view.get("you", {})
    var ids: Array = you.get("timeline", [])
    var cursor: int = int(you.get("exec_index", 0))
    var rows: Array = []
    for i in range(ids.size()):
        # Id inconnu de la db locale (food-wars-028) : libellé de repli, jamais de
        # ligne sautée, sinon le curseur exec_index désignerait la mauvaise étape.
        var name := _action_name(db, ids[i])
        var status := "pending"
        if i < cursor:
            status = "done"
        elif i == cursor:
            status = "current"
        rows.append({"index": i, "name": name, "state": status})
    return rows

static func opponent_rows(db: ContentDB, view: Dictionary) -> Array:
    var opponents: Dictionary = view.get("opponents", {})
    var rows: Array = []
    # Ordre de la table, lu dans view.player_order (PlanningPresenter.opponent_ids).
    # Pas l'ordre des clés de `opponents` : JSON les trie chez l'invité
    # (food-wars-030). Pas de tri non plus : l'ordre des joueurs n'est pas
    # alphabétique, et le mélanger ferait mentir les lignes sur qui joue à quelle place.
    for id in PlanningPresenter.opponent_ids(view):
        var o: Dictionary = opponents[id]
        rows.append({
            "id": String(id),
            "timeline_text": _action_names(db, o.get("timeline", []), int(o.get("exec_index", 0))),
            "dish_text": _dish_text(o.get("dish", {})),
            "ready": bool(o.get("ready", false)),
            "hand_count": int(o.get("hand_count", 0)),
        })
    return rows

static func _action_names(db: ContentDB, ids: Array, cursor: int) -> String:
    var parts: Array = []
    for i in range(ids.size()):
        var name := _action_name(db, ids[i])
        if i == cursor:
            parts.append("[%s]" % name)
        else:
            parts.append(name)
    return " → ".join(PackedStringArray(parts))

static func _action_name(db: ContentDB, id) -> String:
    if not db.actions.has(id):
        return PlanningPresenter.unknown_label(id)
    return (db.actions[id] as ActionRes).display_name

static func _dish_text(dish: Dictionary) -> String:
    var parts: Array = []
    for k in Stats.KEYS:
        parts.append("%s %d" % [k, int(dish.get(k, 0))])
    return "  ".join(PackedStringArray(parts))

# Critère « événements aléatoires annoncés à l'écran » (food-wars-023).
# EventScheduler produit {"type": "event_fired", "event_id", "description"} ;
# `description` porte déjà le display_name lisible, aucune traduction à faire.
# Les autres types d'événements sont ignorés : on n'annonce que ce qui tombe du
# hasard, pas les coups joués. Partagé par les trois écrans de phase : le cœur
# tire des événements en planning comme en exécution (food-wars-029).
static func event_lines(events: Array) -> Array:
    var lines: Array = []
    for e in events:
        if String(e.get("type", "")) == "event_fired":
            lines.append("⚡ %s" % String(e.get("description", e.get("event_id", ""))))
    return lines
