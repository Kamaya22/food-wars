---
type: mecanique
ordre: 4
resume: Les actions de cuisine, leur durée et leur exécution en temps réel
phases: [planning, execution]
sources: [core/systems/timeline.gd, content/source/actions.yaml]
aliases: [Timeline, Actions]
tags: [food-wars/mecanique]
---
# Timeline et actions

La **timeline** est la liste ordonnée des actions qu'un joueur compose pendant le
planning (6 au plus). Pendant l'exécution, elle se déroule **toute seule** : le joueur ne
la pilote plus, il ne peut plus que jouer des [[Cartes|cartes]].

## Les actions

> [!note] Instantané du contenu
> Recopié depuis `content/source/actions.yaml` le 2026-11-13.

| Action | Durée | Effet sur le plat | Valeur au jugement |
|---|:-:|---|:-:|
| Cuire | 45 s | umami +2, acide −1 | 3.0 |
| Assaisonner | 15 s | umami +1, sucre +1 | 1.5 |
| Mixer | 20 s | texture +3 | 0 |

Une action n'apporte son effet **qu'une fois terminée**. Six *Cuire* durent 270 s et
tiennent dans les 330 s de l'exécution, même avec une coupure de 5 s. Avec le contenu
actuel, **toute timeline va donc jusqu'au bout.**

## Comment le temps s'écoule

À chaque tick, pour chaque joueur (`Timeline.advance`) :

```mermaid
flowchart TD
  T([tick de delta secondes]) --> D{"Délai en cours ?<br/>exec_delay_left > 0"}
  D -- oui --> C[On consomme d'abord le délai]
  D -- non --> A
  C --> A{"Reste du temps<br/>et des actions ?"}
  A -- non --> F([fin du tick])
  A -- oui --> P[L'action courante avance]
  P --> E{Durée atteinte ?}
  E -- non --> F
  E -- oui --> N["action_completed<br/>exec_index + 1"]
  N --> K{Deck non vide ?}
  K -- oui --> DR["card_drawn :<br/>la 1re carte du deck va en main"]
  K -- non --> A
  DR --> A
```

Deux timelines différentes, côte à côte. Le joueur A cuit six fois, le joueur B varie.
À 240 s d'exécution, une [[Événements aléatoires|coupure de courant]] gèle les deux
cuisines pendant 5 s :

```mermaid
gantt
  title Exécution (en secondes depuis le début de la phase)
  dateFormat X
  axisFormat %M:%S
  section Joueur A
  Cuire 1                 : 0, 45s
  Cuire 2                 : 45, 45s
  Cuire 3                 : 90, 45s
  Cuire 4                 : 135, 45s
  Cuire 5                 : 180, 45s
  Cuire 6 (gelé de 240 à 245 s) : crit, 225, 50s
  section Joueur B
  Assaisonner             : 0, 15s
  Cuire                   : 15, 45s
  Mixer                   : 60, 20s
  Cuire                   : 80, 45s
  Assaisonner             : 125, 15s
  Mixer                   : 140, 20s
  section Événements
  Coupure de courant      : milestone, 240, 0s
  Fin de l'exécution      : milestone, 330, 0s
```

La timeline de B est finie à 160 s : la coupure ne lui coûte rien. A la subit en
pleine cuisson et termine à 275 s au lieu de 270. Le plat de A n'est pas plus faible
pour autant : sa dernière cuisson tombe toujours avant la fin du chrono.

> [!tip] Pourquoi l'ordre compte quand même
> Les effets s'additionnent, donc l'ordre ne change pas le plat final (voir
> [[Stats et saveurs]]). Il décide en revanche **quelle action est en cours à quel
> moment**, et c'est ce qui rend jouables les cartes contextuelles. Il décide aussi
> du rythme de pioche : une action courte fait piocher plus tôt.

## Écarts

- [ecart:: Nombre d'actions] : [design:: 5 à 6 actions] · [code:: seul le maximum de 6 est vérifié ; une timeline vide est acceptée]
