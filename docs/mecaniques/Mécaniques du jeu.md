---
type: index
aliases: [Mécaniques, Règles du jeu]
tags: [food-wars/index, food-wars/mecanique]
---
# Mécaniques du jeu

Comment se joue un duel Food Wars, **tel que le code le fait aujourd'hui**. Chaque note
cite les fichiers du cœur qui portent la règle. Quand le game design
(`docs/food_wars_requirements.yaml`) et le code divergent, l'écart est relevé et repris
dans le tableau en bas de cette page.

> [!summary] Un duel en une phrase
> Deux chefs disposent chacun de **10 points de budget**. Ils choisissent des ingrédients et
> une suite d'actions de cuisine, cuisinent en temps réel en se lançant des cartes, puis
> un juge additionne les saveurs pondérées : **le plat qui a le plus gros score gagne.**

![[anatomie-d-un-plat.excalidraw]]

## La boucle d'un match

```mermaid
flowchart LR
  subgraph PL["Planning — 150 s"]
    direction TB
    I[Choisir des ingrédients] --> T[Composer la timeline d'actions]
    T --> CG[Jouer des cartes globales]
    CG --> RD[Se déclarer prêt]
  end
  subgraph EX["Exécution — 330 s"]
    direction TB
    RUN[La timeline s'exécute seule] --> DRAW[Chaque action finie fait piocher une carte]
    DRAW --> PLAY[Jouer des cartes globales ou contextuelles]
    EV[Un événement aléatoire frappe les deux joueurs] -.-> RUN
  end
  subgraph JU["Jugement — 60 s"]
    direction TB
    SC[Score = Σ stat × poids] --> WIN[Vainqueur ou égalité]
  end
  PL --> EX --> JU
```

## Les notes, dans l'ordre de lecture

```dataview
TABLE WITHOUT ID
  file.link AS "Note",
  resume AS "En bref",
  phases AS "Phases",
  sources AS "Code"
FROM #food-wars/mecanique
WHERE type = "mecanique"
SORT ordre ASC
```

## Écarts entre le design et le code

Chaque note relève ses écarts sous forme de champs Dataview (`[ecart:: …]`). Le tableau
ci-dessous les rassemble : c'est la liste des règles encore à trancher ou à coder.

```dataview
TABLE WITHOUT ID
  L.ecart AS "Écart",
  L.design AS "Le design dit",
  L.code AS "Le code fait",
  file.link AS "Note"
FROM #food-wars/mecanique
FLATTEN file.lists AS L
WHERE L.ecart
SORT file.name ASC
```

Les questions encore ouvertes dans le game design (`open_questions`) : la taille exacte de
la main de départ, le ratio entre cartes contextuelles et globales, la formule du bonus
d'originalité, les rendements décroissants quand une stat s'empile, la durée de chaque
phase et le mode Exploration. Le code a déjà tranché certaines d'entre elles par
une valeur de config (main de 2 cartes, phases de 150/330/60 s). Les autres ne sont pas
codées.

## Voir aussi

- [[Accueil]] pour l'architecture technique.
- [[2026-07-19-food-wars-plan2-coeur-partie-phases|Plan 2]], qui a construit ces règles.
