class_name ViewSignature
extends RefCounted

# Empreinte du contenu AFFICHABLE d'une vue, minuteur exclu. MatchSession émet
# view_updated à chaque frame (phase_time_left bouge en continu) ; un écran qui
# reconstruirait ses listes à chaque émission clignoterait et perdrait la
# sélection en cours. Signature identique ⇒ rien à redessiner.
static func of(view: Dictionary) -> String:
    if view.is_empty():
        return ""
    var you: Dictionary = view.get("you", {})
    var parts: Array = [
        str(view.get("phase", -1)),
        str(you.get("budget_left", 0)),
        ",".join(PackedStringArray(you.get("ingredients", []))),
        ",".join(PackedStringArray(you.get("timeline", []))),
        ",".join(PackedStringArray(you.get("hand", []))),
        str(you.get("ready", false)),
        str(you.get("exec_index", 0)),
        # Le plat DOIT entrer dans la signature : une carte jouée ou un event_fired
        # modifie les stats sans toucher ni la timeline ni les ingrédients. Sans
        # cette ligne, la ligne « Plat » reste figée à l'écran alors que le score
        # bouge — le joueur verrait un plat faux jusqu'au prochain autre changement.
        JSON.stringify(you.get("dish", {})),
        JSON.stringify(view.get("result", {})),
    ]
    var opponents: Dictionary = view.get("opponents", {})
    var ids: Array = opponents.keys()
    ids.sort()
    for id in ids:
        var o: Dictionary = opponents[id]
        parts.append("%s/%s/%s/%s/%s/%s/%s" % [
            String(id),
            ",".join(PackedStringArray(o.get("ingredients", []))),
            ",".join(PackedStringArray(o.get("timeline", []))),
            str(o.get("ready", false)),
            str(o.get("exec_index", 0)),
            # Idem côté adverse : son plat évolue, et hand_count est la seule
            # information de main que `_public_view` laisse passer.
            JSON.stringify(o.get("dish", {})),
            str(o.get("hand_count", 0)),
        ])
    return "|".join(PackedStringArray(parts))
