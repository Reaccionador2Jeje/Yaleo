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
