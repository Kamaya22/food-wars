class_name JudgmentPresenter
extends RefCounted

# La vue ne porte pas l'identité de son lecteur (you / opponents sont relatifs) :
# le local_id vient de MatchSession.local_id().
#
# Convention d'ordre, valable dans tout ce fichier : l'ordre des joueurs est celui de
# la table, lu dans `view.player_order` via PlanningPresenter.in_table_order. Jamais
# l'ordre des clés de `opponents` ou de `result.scores` : vrai chez l'hôte, il est
# trié alphabétiquement chez l'invité, la vue ayant traversé JSON (food-wars-030).
# Jamais de tri alphabétique non plus : l'ordre de la table n'a aucune raison de
# l'être, et trier a déjà produit un bug de désignation de cible (food-wars-022).

static func outcome_text(view: Dictionary, local_id: String) -> String:
    var result: Dictionary = view.get("result", {})
    if result.is_empty() or not result.has("winner"):
        return "—"
    var winner := String(result.get("winner", ""))
    if winner == "":
        return "ÉGALITÉ"
    return "VICTOIRE" if winner == local_id else "DÉFAITE"

static func verdict_lines(view: Dictionary, local_id: String) -> Array:
    var result: Dictionary = view.get("result", {})
    var scores: Dictionary = result.get("scores", {})
    var ids: Array = PlanningPresenter.in_table_order(view, scores.keys())
    # Le joueur local passe en tête quelle que soit sa place à la table : c'est sa
    # ligne qu'il cherche en premier.
    if ids.has(local_id):
        ids.erase(local_id)
        ids.push_front(local_id)
    var lines: Array = []
    for id in ids:
        var who := "Vous" if String(id) == local_id else String(id)
        lines.append("%s : %.1f" % [who, float(scores[id])])
    return lines

# Critère « les deux plats révélés en phase de jugement » (food-wars-023).
# En JUDGMENT la vue porte you.dish ET opponents[].dish : la révélation ne demande
# aucune levée de filtre, `_public_view` laissait déjà passer le plat.
static func dish_comparison(view: Dictionary) -> Array:
    var mine: Dictionary = (view.get("you", {}) as Dictionary).get("dish", {})
    var theirs: Dictionary = _opponent_dish(view)
    var rows: Array = []
    for k in Stats.KEYS:
        rows.append({
            "stat": String(k),
            "mine": int(mine.get(k, 0)),
            "theirs": int(theirs.get(k, 0)),
        })
    return rows

# Critère « détail du score par critère » (food-wars-023).
# JudgmentEngine.score_dish somme dish[c.id] * c.weight sur db.criteria ; on refait
# la même somme terme à terme. Aucune modification de core/ : la vue porte les deux
# plats, et les pondérations vivent dans le contenu que le client a déjà chargé.
static func score_breakdown(db: ContentDB, view: Dictionary) -> Array:
    var mine: Dictionary = (view.get("you", {}) as Dictionary).get("dish", {})
    var theirs: Dictionary = _opponent_dish(view)
    var rows: Array = []
    # Ici le tri EST légitime, contrairement aux joueurs : les critères sont du
    # contenu, sans ordre de table, et une liste stable se lit mieux.
    var ids: Array = db.criteria.keys()
    ids.sort()
    for cid in ids:
        var c: CriterionRes = db.criteria[cid]
        var m: int = int(mine.get(c.id, 0))
        var t: int = int(theirs.get(c.id, 0))
        rows.append({
            "criterion": c.id,
            "weight": c.weight,
            "mine": m,
            "theirs": t,
            "mine_points": float(m) * c.weight,
            "theirs_points": float(t) * c.weight,
        })
    return rows

# 1v1 : `opponents` n'a qu'une entrée. À plus de deux joueurs, c'est l'adversaire
# assis en premier à la table selon `view.player_order` — le même que celui que vise
# une carte contextuelle, chez l'hôte comme chez l'invité.
static func _opponent_dish(view: Dictionary) -> Dictionary:
    var opponents: Dictionary = view.get("opponents", {})
    var ids: Array = PlanningPresenter.opponent_ids(view)
    if ids.is_empty():
        return {}
    return (opponents[ids[0]] as Dictionary).get("dish", {})
