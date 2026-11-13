---
type: index
aliases: [Accueil, Home]
tags: [food-wars/index]
---
# Food Wars — Accueil

Duel culinaire 1v1 en ligne sur Godot 4.5 / GDScript. Cette page est le point d'entrée
du coffre Obsidian : le dépôt entier s'ouvre comme coffre, et les tableaux ci-dessous
se calculent à partir des propriétés des fichiers. Ils sont donc toujours à jour, même quand la
prose des documents ne l'est plus.

> [!info] Plugins attendus
> - **Dataview** pour les tableaux (sinon, ils s'affichent comme des blocs de code).
> - **Excalidraw** pour le schéma modifiable.
> - **Mermaid** est intégré à Obsidian : rien à installer.
>
> À installer depuis *Paramètres → Modules complémentaires de la communauté*. La config
> du coffre (dossiers exclus, réglages Excalidraw) est versionnée dans `.obsidian/`.

## Par où commencer

| Besoin | Document |
|---|---|
| Comprendre les règles du jeu | [[Mécaniques du jeu]] |
| Vue d'ensemble, installation, tests | [[README]] |
| Jalons et tickets | [[roadmap]] |
| Pourquoi l'architecture est ainsi | [[2026-07-19-food-wars-architecture-design\|Spec architecture]] |
| Jouer une partie à la main, avec le vrai réseau | [[MANUAL-E2E\|Checklist E2E manuelle]] |
| Le relais WebSocket | [[relay/README\|Relais WebSocket]] |
| Le game design (YAML, hors Obsidian) | `docs/food_wars_requirements.yaml` |

## Architecture

![[architecture.excalidraw]]

La même chose en Mermaid, rendue sans plugin :

```mermaid
flowchart TB
  P["Présentation<br/>presentation/"]:::pres
  N["Réseau / session<br/>net/"]:::net
  C["Cœur de logique — pur, headless<br/>core/"]:::core
  D["Contenu<br/>content/ — YAML → JSON → Resources"]:::content
  R["Relais Node<br/>relay/ — aucune règle"]:::relay
  P -- "view() / submit(intent)" --> N
  N -- "intents → GameCore" --> C
  C -- "ContentDB" --> D
  N -. "WebSocket" .-> R
  classDef pres fill:#a5d8ff,stroke:#1971c2,color:#0b2c4d
  classDef net fill:#d0bfff,stroke:#6741d9,color:#2b1866
  classDef core fill:#b2f2bb,stroke:#2f9e44,color:#12361a
  classDef content fill:#ffd8a8,stroke:#e8590c,color:#4a1d02
  classDef relay fill:#e9ecef,stroke:#495057,color:#212529
```

### Déroulé d'un match

```mermaid
stateDiagram-v2
  direction LR
  [*] --> PLANNING
  PLANNING --> EXECUTION : tous prêts, ou temps écoulé
  EXECUTION --> JUDGMENT : temps écoulé
  JUDGMENT --> FINISHED : temps écoulé (match_finished)
  FINISHED --> [*]
```

Source : `core/systems/phase_machine.gd`, enum `GameState.Phase`.

### Protocole avec le relais

```mermaid
sequenceDiagram
  participant H as Hôte
  participant R as Relais
  participant G as Invité
  H->>R: create
  R-->>H: created{code}
  G->>R: join{code}
  R-->>H: room_ready{role: host, seed, opponent_id}
  R-->>G: room_ready{role: guest, seed, opponent_id}
  G->>R: message avec kind (intent)
  R->>H: transféré verbatim
  H->>R: message avec kind (snapshot filtré)
  R->>G: transféré verbatim
  Note over R,G: déconnexion → peer_left, fenêtre de 30 s
  R-->>H: peer_rejoined (resync) ou room_closed
```

## Avancement

```dataview
TABLE WITHOUT ID
  key AS "Jalon",
  length(rows) AS "Tickets",
  length(filter(rows.status, (s) => s = "done")) AS "Terminés",
  length(filter(rows.type, (t) => t = "bug")) AS "dont bugs"
FROM "features"
GROUP BY milestone
SORT key ASC
```

### Tickets ouverts

```dataview
TABLE WITHOUT ID
  file.link AS "Ticket",
  title AS "Titre",
  type AS "Type",
  status AS "Statut",
  priority AS "Priorité",
  map(depends_on, (d) => link(d)) AS "Dépend de"
FROM "features"
WHERE status != "done"
SORT file.name ASC
```

### Tous les tickets

```dataview
TABLE WITHOUT ID
  file.link AS "Ticket",
  title AS "Titre",
  milestone AS "Jalon",
  type AS "Type",
  status AS "Statut"
FROM "features"
SORT file.name ASC
```

### Graphe des dépendances

Généré depuis le champ `depends_on` des tickets. Cliquer sur un nœud ouvre le ticket.
Vert : terminé. Orange : ouvert. Ce graphe est figé : il faut le régénérer quand des
tickets sont ajoutés (le tableau Dataview ci-dessus, lui, se met à jour tout seul).

```mermaid
flowchart LR
  subgraph M1["M1 — Fondations & contenu"]
    food-wars-001[food-wars-001]
    food-wars-002[food-wars-002]
    food-wars-003[food-wars-003]
    food-wars-004[food-wars-004]
    food-wars-005[food-wars-005]
  end
  subgraph M2["M2 — Cœur de partie & machine à phases"]
    food-wars-006[food-wars-006]
    food-wars-007[food-wars-007]
    food-wars-008[food-wars-008]
    food-wars-009[food-wars-009]
    food-wars-010[food-wars-010]
    food-wars-011[food-wars-011]
  end
  subgraph M3["M3 — Réseau, couche moteur"]
    food-wars-012[food-wars-012]
    food-wars-013[food-wars-013]
    food-wars-014[food-wars-014]
  end
  subgraph M4["M4 — Transport réel : relais + WebSocket"]
    food-wars-015[food-wars-015]
    food-wars-016[food-wars-016]
    food-wars-017[food-wars-017]
    food-wars-018[food-wars-018]
    food-wars-019[food-wars-019]
  end
  subgraph M5["M5 — Couche de présentation"]
    food-wars-020[food-wars-020]
    food-wars-021[food-wars-021]
    food-wars-022[food-wars-022]
    food-wars-023[food-wars-023]
    food-wars-024[food-wars-024]
  end
  subgraph BUGS["Bugs ouverts"]
    food-wars-025[food-wars-025]
    food-wars-026[food-wars-026]
    food-wars-027[food-wars-027]
    food-wars-028[food-wars-028]
    food-wars-029[food-wars-029]
    food-wars-030[food-wars-030]
    food-wars-031[food-wars-031]
    food-wars-032[food-wars-032]
  end
  food-wars-001 --> food-wars-002
  food-wars-001 --> food-wars-003
  food-wars-003 --> food-wars-004
  food-wars-002 --> food-wars-005
  food-wars-003 --> food-wars-005
  food-wars-002 --> food-wars-006
  food-wars-006 --> food-wars-007
  food-wars-007 --> food-wars-008
  food-wars-008 --> food-wars-009
  food-wars-005 --> food-wars-010
  food-wars-009 --> food-wars-010
  food-wars-010 --> food-wars-011
  food-wars-011 --> food-wars-012
  food-wars-012 --> food-wars-013
  food-wars-013 --> food-wars-014
  food-wars-014 --> food-wars-015
  food-wars-015 --> food-wars-016
  food-wars-016 --> food-wars-017
  food-wars-016 --> food-wars-018
  food-wars-018 --> food-wars-019
  food-wars-018 --> food-wars-020
  food-wars-020 --> food-wars-021
  food-wars-020 --> food-wars-022
  food-wars-022 --> food-wars-023
  food-wars-021 --> food-wars-024
  food-wars-022 --> food-wars-024
  food-wars-023 --> food-wars-024
  food-wars-021 --> food-wars-025
  food-wars-021 --> food-wars-026
  food-wars-022 --> food-wars-027
  food-wars-022 --> food-wars-028
  food-wars-023 --> food-wars-029
  food-wars-023 --> food-wars-030
  food-wars-024 --> food-wars-031
  food-wars-024 --> food-wars-032
  classDef done fill:#d3f0dc,stroke:#2f8a4c,color:#14361f
  classDef open fill:#fde2c8,stroke:#c46a12,color:#4a2605
  class food-wars-001,food-wars-002,food-wars-003,food-wars-004,food-wars-005,food-wars-006,food-wars-007,food-wars-008,food-wars-009,food-wars-010,food-wars-011,food-wars-012,food-wars-013,food-wars-014,food-wars-015,food-wars-016,food-wars-017,food-wars-018,food-wars-019,food-wars-020,food-wars-021,food-wars-022,food-wars-023,food-wars-024 done
  class food-wars-025,food-wars-026,food-wars-027,food-wars-028,food-wars-029,food-wars-030,food-wars-031,food-wars-032 open
  class food-wars-001,food-wars-002,food-wars-003,food-wars-004,food-wars-005,food-wars-006,food-wars-007,food-wars-008,food-wars-009,food-wars-010,food-wars-011,food-wars-012,food-wars-013,food-wars-014,food-wars-015,food-wars-016,food-wars-017,food-wars-018,food-wars-019,food-wars-020,food-wars-021,food-wars-022,food-wars-023,food-wars-024,food-wars-025,food-wars-026,food-wars-027,food-wars-028,food-wars-029,food-wars-030,food-wars-031,food-wars-032 internal-link
```

## Specs et plans

Chaque plan pointe vers sa spec (`spec`) et vers les tickets qu'il livre (`features`).

```dataview
TABLE WITHOUT ID
  file.link AS "Document",
  type AS "Type",
  milestone AS "Jalon",
  date AS "Date",
  choice(type = "plan", spec, plans) AS "Spec / plans liés"
FROM "docs/superpowers"
SORT date ASC, type DESC
```

## Hors du coffre

Obsidian ignore les dossiers cachés. Les découpages en tâches de
`.claude-project/03-features/*/tasks.md` et la config des agents dans `.claude/` ne sont
donc visibles ni ici ni dans le graphe. Ces chemins ne peuvent pas être déplacés : les
commandes `/feature`, `/plan` et `/research` les lisent en dur.
