# Harbor brand

A paper boat: the simplest boat a person could fold, sitting in Harbor. Chosen by the CEO on 2026-12-20 (teal hull, light sail, on the app's dark background).

| File | Use |
| --- | --- |
| `harbor-symbol.svg` | The symbol: the boat on the dark rounded square |
| `harbor-mark.svg` | The boat alone in `currentColor` |

The app icon is drawn from the same geometry by `scripts/draw-icon.swift`, on the macOS icon grid (an 824 point body on a 1024 canvas).

Geometry: 64-unit grid, square corner radius 14. Hull `M10 36h44L46 50H18z`, sail `M22 36l10-22 10 22z`. The boat reads at 16 px without a separate small cut.

Colors: background `#191919` (claude.ai dark), hull `#2bc6a5` (the theme's teal), sail `#efefef` (the theme's foreground).
