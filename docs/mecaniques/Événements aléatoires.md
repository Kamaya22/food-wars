---
type: mecanique
ordre: 6
resume: Les imprévus de cuisine qui frappent les deux joueurs à intervalle fixe
phases: [planning, execution]
sources: [core/systems/event_scheduler.gd, content/source/events.yaml]
aliases: [Événements, Imprévus]
tags: [food-wars/mecanique]
---
# Événements aléatoires

Un chrono d'événements tourne pendant le planning et l'exécution. Chaque fois qu'il
atteint zéro, **un** événement est tiré au sort parmi ceux de la phase en cours, puis
appliqué **aux deux joueurs à la fois**.

```mermaid
sequenceDiagram
  participant C as Chrono (240 s)
  participant S as EventScheduler
  participant A as Joueur A
  participant B as Joueur B
  Note over C: relancé à 240 s à l'entrée de l'exécution
  C->>S: atteint 0
  S->>S: candidats = événements dont trigger_window = phase en cours
  S->>S: tirage avec le Rng seedé
  S->>A: effet appliqué
  S->>B: même effet appliqué
  S-->>C: relancé à 240 s
```

| Événement | Fenêtre | Effet |
|---|---|---|
| **Coupure de courant** | exécution | les deux timelines sont gelées 5 s |

*(Instantané de `content/source/events.yaml`, 2026-11-13.)*

## Ce que ça donne en pratique

- Le chrono commence à 240 s. Le planning n'en dure que 150 : **aucun événement ne tombe
  pendant le planning**, et le contenu n'en prévoit d'ailleurs aucun pour cette phase.
- À l'entrée de l'exécution, le chrono est **relancé à 240 s**. Sur 330 s d'exécution, il
  y a donc **exactement un événement par match**, à la 240e seconde.
- L'événement frappe les deux joueurs de la même façon. Ce qui change, c'est où chacun
  en est : un joueur dont la timeline est finie ne perd rien (voir le diagramme de
  [[Timeline et actions]]).

> [!info] Un délai posé pendant le planning serait perdu
> L'entrée en exécution remet `exec_delay_left` à 0 pour les deux joueurs. Un futur
> événement de planning de type `delay_execution_seconds` n'aurait donc aucun effet.
> Il faudra s'en souvenir le jour où on en écrit un.

## Écarts

- [ecart:: Fréquence] : [design:: un événement par tranche de 4 min] · [code:: 240 s, conforme ; mais le chrono est relancé à chaque phase, donc un seul événement par match en pratique]
