---
excalidraw-plugin: parsed
tags: [excalidraw, food-wars/diagramme]
aliases: [Schéma d'architecture]
---
==⚠  Switch to EXCALIDRAW VIEW in the MORE OPTIONS menu of this document. ⚠==

# Excalidraw Data

## Text Elements
Food Wars — quatre couches, dépendances descendantes ^ylnkmkfj

La logique de jeu ne connaît ni le rendu, ni le réseau. ^23hb7k52

Présentation
presentation/ ^uvetgpj5

Réseau / session
net/ ^i46q6o8p

Cœur de logique (pur, headless)
core/ ^xuql1vpx

Contenu
content/ (YAML → JSON → Resources) ^8570zost

Relais Node
relay/ (aucune règle) ^sr2yxuaz

view / submit ^dhfdpb95

intents ^q33y0jvf

ContentDB ^pr3emny4

WebSocket ^4pvqps49

%%
## Drawing
```json
{
  "type": "excalidraw",
  "version": 2,
  "source": "https://github.com/zsviczian/obsidian-excalidraw-plugin",
  "elements": [
    {
      "id": "ylnkmkfj",
      "type": "text",
      "x": 0,
      "y": -90,
      "width": 760,
      "height": 35,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 1217071533,
      "version": 1,
      "versionNonce": 54596157,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "Food Wars — quatre couches, dépendances descendantes",
      "originalText": "Food Wars — quatre couches, dépendances descendantes",
      "fontSize": 28,
      "fontFamily": 1,
      "textAlign": "left",
      "verticalAlign": "middle",
      "containerId": null,
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "23hb7k52",
      "type": "text",
      "x": 0,
      "y": -50,
      "width": 760,
      "height": 25,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 1308251238,
      "version": 1,
      "versionNonce": 2146448123,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "La logique de jeu ne connaît ni le rendu, ni le réseau.",
      "originalText": "La logique de jeu ne connaît ni le rendu, ni le réseau.",
      "fontSize": 18,
      "fontFamily": 1,
      "textAlign": "left",
      "verticalAlign": "middle",
      "containerId": null,
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "fqkute8x",
      "type": "rectangle",
      "x": 0,
      "y": 0,
      "width": 420,
      "height": 90,
      "angle": 0,
      "strokeColor": "#1971c2",
      "backgroundColor": "#a5d8ff",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": {
        "type": 3
      },
      "seed": 142847255,
      "version": 1,
      "versionNonce": 917958362,
      "isDeleted": false,
      "boundElements": [
        {
          "type": "text",
          "id": "uvetgpj5"
        },
        {
          "type": "arrow",
          "id": "3ekoi7n2"
        }
      ],
      "updated": 1,
      "link": null,
      "locked": false
    },
    {
      "id": "uvetgpj5",
      "type": "text",
      "x": 10,
      "y": 20.0,
      "width": 400,
      "height": 50,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 1220376615,
      "version": 1,
      "versionNonce": 1144231461,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "Présentation\npresentation/",
      "originalText": "Présentation\npresentation/",
      "fontSize": 20,
      "fontFamily": 1,
      "textAlign": "center",
      "verticalAlign": "middle",
      "containerId": "fqkute8x",
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "9rmf5jju",
      "type": "rectangle",
      "x": 0,
      "y": 160,
      "width": 420,
      "height": 90,
      "angle": 0,
      "strokeColor": "#6741d9",
      "backgroundColor": "#d0bfff",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": {
        "type": 3
      },
      "seed": 2059658340,
      "version": 1,
      "versionNonce": 850084142,
      "isDeleted": false,
      "boundElements": [
        {
          "type": "text",
          "id": "i46q6o8p"
        },
        {
          "type": "arrow",
          "id": "3ekoi7n2"
        },
        {
          "type": "arrow",
          "id": "vtglhj6f"
        },
        {
          "type": "arrow",
          "id": "jclkmoao"
        }
      ],
      "updated": 1,
      "link": null,
      "locked": false
    },
    {
      "id": "i46q6o8p",
      "type": "text",
      "x": 10,
      "y": 180.0,
      "width": 400,
      "height": 50,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 363051458,
      "version": 1,
      "versionNonce": 586795701,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "Réseau / session\nnet/",
      "originalText": "Réseau / session\nnet/",
      "fontSize": 20,
      "fontFamily": 1,
      "textAlign": "center",
      "verticalAlign": "middle",
      "containerId": "9rmf5jju",
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "qu8ozntz",
      "type": "rectangle",
      "x": 0,
      "y": 320,
      "width": 420,
      "height": 90,
      "angle": 0,
      "strokeColor": "#2f9e44",
      "backgroundColor": "#b2f2bb",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": {
        "type": 3
      },
      "seed": 285761882,
      "version": 1,
      "versionNonce": 2013847119,
      "isDeleted": false,
      "boundElements": [
        {
          "type": "text",
          "id": "xuql1vpx"
        },
        {
          "type": "arrow",
          "id": "vtglhj6f"
        },
        {
          "type": "arrow",
          "id": "li2vsoip"
        }
      ],
      "updated": 1,
      "link": null,
      "locked": false
    },
    {
      "id": "xuql1vpx",
      "type": "text",
      "x": 10,
      "y": 340.0,
      "width": 400,
      "height": 50,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 144989482,
      "version": 1,
      "versionNonce": 248073224,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "Cœur de logique (pur, headless)\ncore/",
      "originalText": "Cœur de logique (pur, headless)\ncore/",
      "fontSize": 20,
      "fontFamily": 1,
      "textAlign": "center",
      "verticalAlign": "middle",
      "containerId": "qu8ozntz",
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "2u22fcfu",
      "type": "rectangle",
      "x": 0,
      "y": 480,
      "width": 420,
      "height": 90,
      "angle": 0,
      "strokeColor": "#e8590c",
      "backgroundColor": "#ffd8a8",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": {
        "type": 3
      },
      "seed": 1757362506,
      "version": 1,
      "versionNonce": 1616045416,
      "isDeleted": false,
      "boundElements": [
        {
          "type": "text",
          "id": "8570zost"
        },
        {
          "type": "arrow",
          "id": "li2vsoip"
        }
      ],
      "updated": 1,
      "link": null,
      "locked": false
    },
    {
      "id": "8570zost",
      "type": "text",
      "x": 10,
      "y": 500.0,
      "width": 400,
      "height": 50,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 1597474969,
      "version": 1,
      "versionNonce": 1262040604,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "Contenu\ncontent/ (YAML → JSON → Resources)",
      "originalText": "Contenu\ncontent/ (YAML → JSON → Resources)",
      "fontSize": 20,
      "fontFamily": 1,
      "textAlign": "center",
      "verticalAlign": "middle",
      "containerId": "2u22fcfu",
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "jvebq8a0",
      "type": "rectangle",
      "x": 640,
      "y": 160,
      "width": 300,
      "height": 90,
      "angle": 0,
      "strokeColor": "#495057",
      "backgroundColor": "#e9ecef",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": {
        "type": 3
      },
      "seed": 1718937960,
      "version": 1,
      "versionNonce": 1687761762,
      "isDeleted": false,
      "boundElements": [
        {
          "type": "text",
          "id": "sr2yxuaz"
        },
        {
          "type": "arrow",
          "id": "jclkmoao"
        }
      ],
      "updated": 1,
      "link": null,
      "locked": false
    },
    {
      "id": "sr2yxuaz",
      "type": "text",
      "x": 650,
      "y": 180.0,
      "width": 280,
      "height": 50,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 83308770,
      "version": 1,
      "versionNonce": 2067509751,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "Relais Node\nrelay/ (aucune règle)",
      "originalText": "Relais Node\nrelay/ (aucune règle)",
      "fontSize": 20,
      "fontFamily": 1,
      "textAlign": "center",
      "verticalAlign": "middle",
      "containerId": "jvebq8a0",
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "3ekoi7n2",
      "type": "arrow",
      "x": 210.0,
      "y": 90,
      "width": 0.0,
      "height": 70,
      "angle": 0,
      "strokeColor": "#495057",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": {
        "type": 2
      },
      "seed": 574429297,
      "version": 1,
      "versionNonce": 754375357,
      "isDeleted": false,
      "boundElements": [
        {
          "type": "text",
          "id": "dhfdpb95"
        }
      ],
      "updated": 1,
      "link": null,
      "locked": false,
      "points": [
        [
          0,
          0
        ],
        [
          0.0,
          70
        ]
      ],
      "lastCommittedPoint": null,
      "startBinding": {
        "elementId": "fqkute8x",
        "focus": 0,
        "gap": 4
      },
      "endBinding": {
        "elementId": "9rmf5jju",
        "focus": 0,
        "gap": 4
      },
      "startArrowhead": null,
      "endArrowhead": "arrow"
    },
    {
      "id": "dhfdpb95",
      "type": "text",
      "x": 140.0,
      "y": 112.5,
      "width": 140,
      "height": 25,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 212972122,
      "version": 1,
      "versionNonce": 786923803,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "view / submit",
      "originalText": "view / submit",
      "fontSize": 16,
      "fontFamily": 1,
      "textAlign": "center",
      "verticalAlign": "middle",
      "containerId": "3ekoi7n2",
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "vtglhj6f",
      "type": "arrow",
      "x": 210.0,
      "y": 250,
      "width": 0.0,
      "height": 70,
      "angle": 0,
      "strokeColor": "#495057",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": {
        "type": 2
      },
      "seed": 2132179414,
      "version": 1,
      "versionNonce": 1314775655,
      "isDeleted": false,
      "boundElements": [
        {
          "type": "text",
          "id": "q33y0jvf"
        }
      ],
      "updated": 1,
      "link": null,
      "locked": false,
      "points": [
        [
          0,
          0
        ],
        [
          0.0,
          70
        ]
      ],
      "lastCommittedPoint": null,
      "startBinding": {
        "elementId": "9rmf5jju",
        "focus": 0,
        "gap": 4
      },
      "endBinding": {
        "elementId": "qu8ozntz",
        "focus": 0,
        "gap": 4
      },
      "startArrowhead": null,
      "endArrowhead": "arrow"
    },
    {
      "id": "q33y0jvf",
      "type": "text",
      "x": 140.0,
      "y": 272.5,
      "width": 140,
      "height": 25,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 820713285,
      "version": 1,
      "versionNonce": 658781297,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "intents",
      "originalText": "intents",
      "fontSize": 16,
      "fontFamily": 1,
      "textAlign": "center",
      "verticalAlign": "middle",
      "containerId": "vtglhj6f",
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "li2vsoip",
      "type": "arrow",
      "x": 210.0,
      "y": 410,
      "width": 0.0,
      "height": 70,
      "angle": 0,
      "strokeColor": "#495057",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": {
        "type": 2
      },
      "seed": 428651699,
      "version": 1,
      "versionNonce": 1319208143,
      "isDeleted": false,
      "boundElements": [
        {
          "type": "text",
          "id": "pr3emny4"
        }
      ],
      "updated": 1,
      "link": null,
      "locked": false,
      "points": [
        [
          0,
          0
        ],
        [
          0.0,
          70
        ]
      ],
      "lastCommittedPoint": null,
      "startBinding": {
        "elementId": "qu8ozntz",
        "focus": 0,
        "gap": 4
      },
      "endBinding": {
        "elementId": "2u22fcfu",
        "focus": 0,
        "gap": 4
      },
      "startArrowhead": null,
      "endArrowhead": "arrow"
    },
    {
      "id": "pr3emny4",
      "type": "text",
      "x": 140.0,
      "y": 432.5,
      "width": 140,
      "height": 25,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 1463899456,
      "version": 1,
      "versionNonce": 1954921048,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "ContentDB",
      "originalText": "ContentDB",
      "fontSize": 16,
      "fontFamily": 1,
      "textAlign": "center",
      "verticalAlign": "middle",
      "containerId": "li2vsoip",
      "lineHeight": 1.25,
      "autoResize": true
    },
    {
      "id": "jclkmoao",
      "type": "arrow",
      "x": 420,
      "y": 205.0,
      "width": 220,
      "height": 0.0,
      "angle": 0,
      "strokeColor": "#495057",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "dashed",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": {
        "type": 2
      },
      "seed": 1185581265,
      "version": 1,
      "versionNonce": 1319743033,
      "isDeleted": false,
      "boundElements": [
        {
          "type": "text",
          "id": "4pvqps49"
        }
      ],
      "updated": 1,
      "link": null,
      "locked": false,
      "points": [
        [
          0,
          0
        ],
        [
          220,
          0.0
        ]
      ],
      "lastCommittedPoint": null,
      "startBinding": {
        "elementId": "9rmf5jju",
        "focus": 0,
        "gap": 4
      },
      "endBinding": {
        "elementId": "jvebq8a0",
        "focus": 0,
        "gap": 4
      },
      "startArrowhead": null,
      "endArrowhead": "arrow"
    },
    {
      "id": "4pvqps49",
      "type": "text",
      "x": 460.0,
      "y": 192.5,
      "width": 140,
      "height": 25,
      "angle": 0,
      "strokeColor": "#1e1e1e",
      "backgroundColor": "transparent",
      "fillStyle": "solid",
      "strokeWidth": 2,
      "strokeStyle": "solid",
      "roughness": 1,
      "opacity": 100,
      "groupIds": [],
      "frameId": null,
      "roundness": null,
      "seed": 1214217474,
      "version": 1,
      "versionNonce": 127342892,
      "isDeleted": false,
      "boundElements": [],
      "updated": 1,
      "link": null,
      "locked": false,
      "text": "WebSocket",
      "originalText": "WebSocket",
      "fontSize": 16,
      "fontFamily": 1,
      "textAlign": "center",
      "verticalAlign": "middle",
      "containerId": "jclkmoao",
      "lineHeight": 1.25,
      "autoResize": true
    }
  ],
  "appState": {
    "gridSize": null,
    "viewBackgroundColor": "#ffffff"
  },
  "files": {}
}
```
%%
