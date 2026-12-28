# Survivor Island

Ludum Dare 50 entry built with Godot 4.7.

## Project Structure

| Directory    | Purpose                           |
|--------------|-----------------------------------|
| `.pi/`       | Pi coding agent extensions & skills (godot_check, godot_test, godot_scene_info) |
| `scripts/`   | `.gd` GDScript files              |
| `levels/`    | Level scenes                      |
| `prefabs/`   | Reusable scene components         |
| `global/`    | Autoloaded singletons (SceneChanger, AudioManager, AssetLoader) |
| `assets/`    | Textures, fonts, and other assets |
| `audio/`     | Music and sound effects           |
| `addons/`    | Godot plugins, not in git (see Setup) |
| `weapons/`   | Weapon scenes and scripts         |
| `effects/`   | Particle effects, one scene each |
| `lights/`    | Lights, one scene each            |
| `mods/`      | Level-up upgrade definitions      |
| `resources/` | Player stats and enemy difficulty |
| `shaders/`   | How the overworld's ground, light and trees are drawn |
| `locale/`    | Localization / translation files  |

Main scene: `global/SceneChanger.tscn`

## Setup

Plugins are not in git. The sound effects (`.sfxr`) need
[gdfxr](https://github.com/timothyqiu/gdfxr) 2.1, and levels don't load properly
without it. Install it before opening the project for the first time:

```sh
git clone --depth 1 --branch 2.1 https://github.com/timothyqiu/gdfxr /tmp/gdfxr
mkdir -p addons && cp -R /tmp/gdfxr/addons/gdfxr addons/
godot --headless --import
```

## pi-godot Extension Tools

This project includes a local `.pi/` installation of **pi-godot** — a set of Pi coding agent extensions for Godot development. These tools provide:

- **`godot_check`** — Validate GDScript syntax via `godot --check-only`
- **`godot_test`** — Run scenes with runtime test flags. Doesn't work here by default: it needs the `godot-runtime-test` addon, which this project doesn't include
- **`godot_scene_info`** — Parse `.tscn` files for node hierarchy, scripts, and signals

See the skill documentation at `.pi/skills/godot/SKILL.md` for usage details.

## Development

The pi-godot extension source lives at [`~/Code/godot/agent/`](../agent/).  
The delivery plan and package manifest are maintained there.  
Edits to the `.pi/` directory here should be mirrored back to that source project.

## Exporting

`legacy/run.sh` builds and starts the Linux version, `legacy/deploy.sh` builds Linux and Web and pushes
them to itch.io with `butler`. Both need the export templates for your Godot version
(Editor → Manage Export Templates).

The colors are made for `hdr_2d`, which does nothing in the web renderer. The web version
needs its own look before it is deployed again.

## Requirements

- Godot 4.7+ on PATH (`brew install godot` or download from [godotengine.org](https://godotengine.org))
- pi coding agent (npm package `@earendil-works/pi-coding-agent`)
