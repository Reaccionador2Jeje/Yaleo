# Project format

Every Yaleo game starts with a `yaleo.json` manifest.

```json
{
  "format_version": 1,
  "engine": "Yaleo",
  "name": "My Game",
  "settings": {
    "dimension": "2d",
    "window": {
      "width": 1280,
      "height": 720,
      "resizable": true
    }
  },
  "main_scene": "scenes/main.json"
}
```

Scenes are JSON documents under `scenes/`. The first scene format stores a name and an entity list. The format version allows future migrations without silently interpreting incompatible project data.

## 0.2 scene entities

Scene files stay at format version 1. Missing optional fields use defaults. A scene may also define a hex RGB background and nonnegative gravity. Object coordinates are their center; Y grows downward, Z is depth. Size contains full extents. Rotations use degrees.

```json
{
  "format_version": 1,
  "name": "Garden",
  "background": "#263345",
  "gravity": 1200,
  "entities": [
    {
      "id": "coin1",
      "name": "Coin",
      "kind": "circle",
      "position": [320, 240, 0],
      "size": [32, 32, 1],
      "rotation": [0, 0, 0],
      "color": "#F4BD47",
      "body": "trigger",
      "controller": "none",
      "visible": true,
      "texture": "",
      "speed": 260,
      "jump": 500,
      "rules": [
        {"event": "touch", "action": "score", "value": 1},
        {"event": "touch", "action": "hide"}
      ]
    }
  ]
}
```

Kinds: rectangle, circle, sprite, cube, pyramid, plane. Bodies: none, static, dynamic, trigger. Controllers: none, platformer (2D), topdown (2D and 3D). Textures are project-relative BMP paths under assets. Rules are data, never evaluated as code.

| Event | When |
| --- | --- |
| start | On scene load/reset |
| tick | Each fixed simulation step |
| touch | When the first controlled entity begins overlapping the object |
| key | On a new press; key is left, right, up, down or jump |

| Action | Parameters |
| --- | --- |
| score | value (default 1) |
| hide | none |
| win | none |
| restart | none |
| move | x, y, z increments per event |
| message | value (text) |
| scene | value (relative path like scenes/scene2.json) |

The rule shown in the editor can be cycled through presets. Custom composed rules can be edited in the JSON. Scene transitions preserve score; restarting resets the current scene. Scene and asset paths cannot escape the project.
