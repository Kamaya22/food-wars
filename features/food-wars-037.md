---
id: food-wars-037
title: "Faux vert : un fichier de test qui ne parse pas est ignoré en silence par GUT, la suite reste verte"
type: bug
status: backlog
priority: medium
tags: [tests, outillage]
project: food-wars
milestone: M5
created: '2026-12-15'
updated: '2026-12-15'
due: null
depends_on: []
---

## Contexte

Relevé pendant la correction de food-wars-028 (run backlog du 2026-12-15).

## Bug constaté

Quand un fichier `tests/test_*.gd` contient une erreur de parse (par exemple un appel
à une fonction qui n'existe pas encore — le cas normal d'un test écrit avant le code
en TDD), GUT 9.5.0 lancé en `-gdir=res://tests` ne le compte pas en échec : il
l'écarte avec un simple avertissement (« does not extend GutTest ») et la suite
rapporte toujours **0 échec**, avec un total de tests inchangé.

Un test de non-régression peut donc être livré sans jamais avoir tourné, et la
suite reste verte.

## Comportement attendu

Un fichier de test qui ne se charge pas fait échouer la suite.

## Pistes

- Un test garde (dans un fichier lui-même minimal) qui énumère `res://tests/test_*.gd`,
  `load()` chacun et vérifie qu'il est un script valide étendant `GutTest` ;
- et/ou un contrôle dans la procédure de lancement : le compteur « Scripts » du
  résumé GUT doit égaler le nombre de fichiers `tests/test_*.gd`.
