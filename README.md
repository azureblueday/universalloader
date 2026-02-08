# starscripts

script loader for roblox executors. pulls scripts from github automatically.

## quick start

edit the config at the top of `loader.lua`:

```lua
local REPO_OWNER = "azureblueday"
local REPO_NAME  = "universalloader"
local REPO_BRANCH = "main"
```

one-liner for your executor:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/azureblueday/universalloader/main/loader.lua"))()
```

## repo structure

```
your-repo/
├── index.json
├── CHANGELOG.md
└── scripts/
    ├── script-name/
    │   ├── script.lua
    │   └── config.json
    └── another-script/
        ├── script.lua
        └── config.json
```

## index.json

```json
[
  {
    "name": "Script Name",
    "folder": "script-name",
    "description": "what it does",
    "tags": ["tag1", "tag2"],
    "author": "you",
    "version": "1.0",
    "category": "Category",
    "entrypoint": "script.lua"
  }
]
```

## config.json

```json
{
  "name": "Script Name",
  "description": "what it does",
  "author": "you",
  "version": "1.0",
  "category": "Category",
  "tags": ["tag1"],
  "entrypoint": "script.lua",
  "settings": {
    "option1": true,
    "option2": 50
  }
}
```

## tabs

- **Scripts** - searchable list with categories, load/copy/config per script
- **Changelog** - fetched from CHANGELOG.md
- **Settings** - auto-update toggle, cache toggle, clear cache, credits (@xm5l)
- **Theme** - 4 presets (Midnight, Abyss, Void, Blood), live switching

## themes

all themes are ultra-dark. click a theme card to switch instantly, no reload needed.

| Theme    | Accent           |
|----------|------------------|
| Midnight | muted blue       |
| Abyss    | deep blue        |
| Void     | purple           |
| Blood    | red              |

## executor support

| Executor     | HTTP Function      |
|--------------|--------------------|
| Synapse X    | `syn.request`      |
| Fluxus       | `fluxus.request`   |
| Script-Ware  | `http_request`     |
| KRNL / Other | `request`          |
| Fallback     | `game:HttpGet`     |

developed by @xm5l
