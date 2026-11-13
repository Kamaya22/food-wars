---
type: mecanique
ordre: 7
resume: La formule du score, les critères pondérés et la désignation du vainqueur
phases: [judgment]
sources: [core/systems/judgment_engine.gd, core/systems/phase_machine.gd, content/source/criteria.yaml]
aliases: [Jugement, Score, Critères]
tags: [food-wars/mecanique]
---
# Jugement et score

À l'instant où l'exécution se termine, l'hôte fige les deux plats et calcule le verdict
(`PhaseMachine.enter_judgment`). Les 60 s de jugement ne servent qu'à l'afficher.

## La formule

$$
\text{score} = \sum_{c \,\in\, \text{critères}} \text{stat}_c \times \text{poids}_c
$$

| Critère | Poids |
|---|:-:|
| umami | 1.5 |
| gras | 0.5 |

*(Instantané de `content/source/criteria.yaml`, 2026-11-13.)*

Donc aujourd'hui : **score = 1.5 × umami + 0.5 × gras**. Une stat absente des critères
ne compte pas. Une stat négative fait baisser le score dès qu'elle a un poids.

```mermaid
flowchart LR
  DA["Plat de A<br/>(actions terminées seulement)"] --> SA["score A"]
  DB["Plat de B"] --> SB["score B"]
  CR[("Critères<br/>criteria.yaml")] --> SA & SB
  SA & SB --> V{Comparaison}
  V -- "A > B" --> WA([A gagne])
  V -- "B > A" --> WB([B gagne])
  V -- "égalité stricte" --> DR(["Match nul<br/>winner vide"])
```

Le résultat, rangé dans `state.result`, a la forme
`{scores: {A: 48.0, B: 22.5}, winner: "A"}`. Les deux scores sont publics, et le
vainqueur vaut `""` en cas d'égalité.

> [!tip] Les critères sont du contenu, pas du code
> Ajouter, retirer ou repondérer un critère se fait dans `criteria.yaml`, sans toucher au
> moteur. C'est le levier d'équilibrage principal : aujourd'hui, la stratégie
> dominante (tout miser sur le bœuf et la cuisson) découle directement de ces deux
> lignes.

## Écarts

- [ecart:: Bonus d'originalité] : [design:: un critère « originalité » calculé selon la rareté de la combinaison de tags] · [code:: absent ; les tags des ingrédients ne servent à rien]
- [ecart:: Critères de jugement] : [design:: liste vide, à définir] · [code:: umami 1.5 et gras 0.5]
