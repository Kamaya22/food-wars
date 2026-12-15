---
id: food-wars-028
title: "Accès non gardés dans PlanningPresenter : un id de contenu inconnu plante l'écran"
type: bug
status: backlog
priority: medium
tags: [presentation, planning, contenu, robustesse]
project: food-wars
milestone: M5
created: 2026-08-02
updated: 2026-08-02
due: null
depends_on: [food-wars-022]
---

## Context

Relevé en revue de code de `food-wars-022`.

`PlanningPresenter` est incohérent avec lui-même sur la robustesse aux identifiants
de contenu inconnus :

- `hand_rows` garde explicitement — `if not db.cards.has(card_id): continue` ;
- `chosen_ingredients` et `timeline_rows` indexent directement `db.ingredients[ids[i]]`
  et `db.actions[ids[i]]`, sans `has()`.

Un identifiant présent dans la vue mais absent de la `ContentDB` locale fait donc
planter l'écran de planning, au lieu de dégrader l'affichage d'une ligne.

Le déclencheur réaliste est un désaccord de contenu entre l'hôte et l'invité : la vue
vient de l'hôte, la `ContentDB` est locale. Or `net/protocol.gd` n'a **aucun**
handshake de version ni de hash de contenu — rien n'empêche deux pairs de jouer avec
des contenus différents. La cause racine est donc antérieure à ce ticket ; seule
l'incohérence de garde est neuve, et c'est elle que ce ticket corrige.

Ce n'est pas la même chose que `food-wars-025` : là, la `ContentDB` est vide au
démarrage ; ici, elle est pleine mais désaccordée avec celle du pair.

## Acceptance criteria

- [ ] `chosen_ingredients` et `timeline_rows` gardent leurs accès comme le fait déjà
      `hand_rows`, et l'écran survit à un id inconnu
- [ ] Le comportement retenu sur id inconnu est explicite et testé — ignorer la ligne
      ou afficher un libellé de repli, mais pas planter
- [ ] Un test encode le cas, en construisant une vue portant un id absent de la db

## Notes

Point voisin, à trancher dans le même passage plutôt qu'à ouvrir séparément :
`PlanningPresenter` lit les bornes de partie dans **sa** `db.match_config`, alors que
le cœur les lit dans `state.config`, le snapshot pris chez l'hôte au `start_match`.
Si les deux diffèrent, le client grise mal. La conséquence reste bénigne — l'hôte est
autoritaire et refuse de toute façon — et le choix a été assumé pour ne pas modifier
`core/`. L'alternative propre serait d'exposer `config` dans `get_view`, ce qui touche
`core/` et demande donc une décision, pas une correction silencieuse.
