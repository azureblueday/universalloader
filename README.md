# Bastion Script Loader

A modern, dark-themed script loader for Roblox executors. Pulls scripts from a GitHub repository automatically.

## Quick Start

1. **Set your repo** — Open `loader.lua` and edit the top variables:

```lua
local REPO_OWNER   = "YourGitHubUsername"
local REPO_NAME    = "bastion-scripts"
local REPO_BRANCH  = "main"
```

2. **Execute** — Paste `loader.lua` into your executor and run it.

## Repository Structure

Your GitHub repo should follow this layout:

```
your-repo/
├── index.json              -- Script manifest (optional but recommended)
├── CHANGELOG.md            -- Shown in the Updates tab
└── scripts/
    ├── aimbot/
    │   ├── script.lua      -- The code that gets executed
    │   └── config.json     -- Metadata & settings
    ├── esp-wallhack/
    │   ├── script.lua
    │   └── config.json
    └── speed-boost/
        ├── script.lua
        └── config.json
```

If `index.json` exists at the repo root, the loader uses it. Otherwise, it auto-discovers script folders via the GitHub API.

## index.json Format

```json
[
  {
    "name": "Aimbot",
    "folder": "aimbot",
    "description": "Smooth aimbot with FOV circle",
    "tags": ["combat", "aim"],
    "author": "YourName",
    "version": "2.1",
    "category": "Combat",
    "lastUpdate": "2025-12-01",
    "entrypoint": "script.lua"
  }
]
```

| Field         | Required | Description                              |
|---------------|----------|------------------------------------------|
| `name`        | Yes      | Display name in the loader               |
| `folder`      | Yes      | Folder name under `scripts/`             |
| `description` | No       | Short description shown on the card      |
| `tags`        | No       | Array of tags for filtering              |
| `author`      | No       | Script author                            |
| `version`     | No       | Version string                           |
| `category`    | No       | Category for sidebar filtering           |
| `lastUpdate`  | No       | Date string shown on card                |
| `entrypoint`  | No       | Filename to execute (default: script.lua)|

## config.json Format

Each script folder can have a `config.json` (or `config.lua`) for metadata:

```json
{
  "name": "Aimbot",
  "description": "Smooth aimbot with FOV circle",
  "author": "YourName",
  "version": "2.1",
  "category": "Combat",
  "tags": ["combat", "aim"],
  "entrypoint": "script.lua",
  "enabledByDefault": false,
  "settings": {
    "smoothness": 0.5,
    "fov": 120,
    "toggleKey": "CapsLock"
  }
}
```

The `settings` object is displayed when the user clicks "Config" on a script card.

## config.lua Alternative

If you prefer Lua over JSON:

```lua
return {
    name = "Aimbot",
    description = "Smooth aimbot with FOV circle",
    author = "YourName",
    version = "2.1",
    category = "Combat",
    tags = {"combat", "aim"},
    entrypoint = "script.lua",
}
```

## Features

- **Live search** — Filters by name, description, and tags with debounced input
- **Category tabs** — Auto-generated from script categories
- **Script cards** — Load, Copy URL, View Config per script
- **Toast notifications** — Success, error, and warning feedback
- **Settings** — Auto-update toggle, cache toggle, accent color picker, clear cache
- **Changelog** — Fetched from CHANGELOG.md in the repo
- **Executor compatibility** — Detects syn.request, http_request, request, fluxus.request
- **File caching** — Uses writefile/readfile when available
- **Mobile support** — Scales UI for small viewports, floating open button
- **Dark theme** — Monaco editor inspired, sharp panels, muted accent

## Executor Compatibility

The loader detects whichever HTTP function is available:

| Executor     | HTTP Function      |
|--------------|--------------------|
| Synapse X    | `syn.request`      |
| Fluxus       | `fluxus.request`   |
| Script-Ware  | `http_request`     |
| KRNL / Other | `request`          |
| Fallback     | `game:HttpGet`     |

File system functions (`writefile`, `readfile`, `isfile`, `makefolder`) are used for caching when available.

## Loadstring Usage

To load from a raw URL (one-liner for your executor):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/YourUser/YourRepo/main/loader.lua"))()
```
