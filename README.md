# dotfiles

Hyprland + Quickshell (`end4-pC`) desktop setup with a built-in **Doom Explorer** (UZDoom-based filesystem explorer + fan-made Doom games launcher).

> Repository root: `~/.config` (`github.com:prathamiscool/dotfiles.git`)

---

## Quick Directory Map

| What | Path | Tracked in Git |
| :--- | :--- | :---: |
| **Wallpapers** | `~/Pictures/Wallpapers` | No |
| **Doom Explorer GIF backgrounds (fanart)** | `~/.config/doom-hyprland/fanarts/` | Yes |
| **Doom Explorer core** | `~/.config/doom-hyprland/` | Yes (runtime/binaries ignored) |
| **Doom Explorer Quickshell widget** | `~/.config/quickshell/end4-pC/modules/ii/background/widgets/doomexplorer/DoomExplorerWidget.qml` | Yes |
| **Downloaded fan-made Doom games** | `~/.local/share/doom-explorer/games/` | No |
| **Doom save files (real directory)** | `~/.local/share/doom-explorer/saves/` | No |
| **Doom save files (convenience symlink)** | `~/Games/Doom-Saves` → `~/.local/share/doom-explorer/saves` | No |
| **UZDoom config (audio, binds, `save_dir`)** | `~/.config/doom-hyprland/config/uzdoom.ini` | Yes |
| **Hyprland custom keybinds** | `~/.config/hypr/custom/keybinds.lua` | Yes |
| **Hyprland lid / clamshell script** | `~/.config/hypr/custom/scripts/lid_clamshell.sh` | Yes |
| **Display state JSON** | `~/.local/state/quickshell/user/displays_state.json` | No |

---

## How Everything Connects

```mermaid
flowchart LR
    WP["~/Pictures/Wallpapers"] --> QS["quickshell/end4-pC"]
    FA["doom-hyprland/fanarts/*.gif"] --> SCAN["doom-hyprland/scan_fanarts.py"]
    SCAN --> W["DoomExplorerWidget.qml"]
    QS --> W
    W -->|"bottom half click"| LAUNCH["doom-hyprland/launch.sh --fullscreen"]
    LAUNCH --> SUP["doom_supervisor.py"]
    SUP --> MAP["doom_mapgen.py + pk3_base/"]
    MAP --> UZD["UZDoom 5.0.4 (Explorer)"]
    UZD -->|"PLAY DOOM menu"| GAMES["~/.local/share/doom-explorer/games/"]
    GAMES --> SAVES["~/.local/share/doom-explorer/saves/"]
    LINK["~/Games/Doom-Saves"] -.symlink.-> SAVES
```

### 1. Wallpapers & Shell (`quickshell/end4-pC`)
- Local wallpapers live in `~/Pictures/Wallpapers` (referenced by `quickshell/end4-pC/services/Wallpapers.qml` as `Directories.pictures + "/Wallpapers"`).
- Add or remove images directly in `~/Pictures/Wallpapers` to update the wallpaper picker.

### 2. Doom Explorer Widget
- Widget QML: `~/.config/quickshell/end4-pC/modules/ii/background/widgets/doomexplorer/DoomExplorerWidget.qml` (loaded by `WidgetsLoader.qml`).
- **Top half**: drags the widget on the desktop.
- **Bottom half**: launches `~/.config/doom-hyprland/launch.sh --fullscreen`.
- **Background GIFs**: `~/.config/doom-hyprland/fanarts/` holds the morphing fanart GIFs (currently 16). Drop more `.gif` files in that folder and `scan_fanarts.py` picks them up automatically.

### 3. Doom Explorer & Games (`doom-hyprland/`)
- `launch.sh` starts `doom_supervisor.py`, which builds `runtime/world.pk3` via `doom_mapgen.py` (using `pk3_base/zscript.zc`, `pk3_base/menudef.txt`, and `wads/freedoom2.wad`).
- **Main Menu**:
  - `EXPLORER`: launches the filesystem explorer (all weapons + OST enabled).
  - `PLAY DOOM`: opens the fan-game submenu (`The Golden Souls 2`, `The Legend of Doom`, `Castlevania: Simon's Destiny`, `Ashes 2063`, `Action Doom 2: Urban Brawl`, `MyHouse`, `REKKR`, `Lilith`, `Freedoom: Phase 2`, `Freedoom: Phase 1`).
  - `OPTIONS`: standard UZDoom options.
  - `EXIT EXPLORER`: closes Doom Explorer completely.
- **Heavy game files stay outside git** in `~/.local/share/doom-explorer/games/`:
  - `freedoom1.wad`
  - `GoldenSouls2/GoldenSouls2_1.3.pk3`
  - `LegendOfDoom.pk3`
  - `SimonsDestiny/Castlevania Simon's Destiny/Castlevania.ipk3`
  - `Ashes2063/AshesStandalone/Resources/` (`freedoom-0.12.1/freedoom2.wad`, `AshesSAMenu.pk3`, `Ashes2063Enriched2_23.pk3`, `Ashes2063EnrichedFDPatch.pk3`)
  - `ActionDoom2/action2.wad`
  - `myhouse.pk3`
  - `REKKR.wad` + `REKKR.deh`
  - `lilith.pk3`

### 4. Game Saves
- Real save folder: `~/.local/share/doom-explorer/saves/`
- Symlink: `~/Games/Doom-Saves` → `~/.local/share/doom-explorer/saves`
- Configured in both:
  - `~/.config/doom-hyprland/config/uzdoom.ini` (`save_dir=/home/plutus/.local/share/doom-explorer/saves`)
  - `~/.config/doom-hyprland/doom_supervisor.py` (passes `-savedir` on every game launch)
- **In-game save/load keys**:
  - `F2`: Save menu
  - `F3`: Load menu
  - `F6`: Quicksave
  - `F9`: Quickload
  - `F10`: Quit menu
  - `F12`: Exit current game back to Doom Explorer (`runtime/game_return.pk3`)

---

## Keybinds

| Shortcut | Action | Defined In |
| :--- | :--- | :--- |
| `SUPER + Escape` | Toggle shell settings overlay | `hypr/custom/keybinds.lua` |
| `SUPER + ALT + D` / `XF86Display` | Toggle display projection switcher | `hypr/custom/keybinds.lua` |
| `SUPER + SHIFT + D` | Open displays dashboard | `hypr/custom/keybinds.lua` |
| `CTRL + SHIFT + Escape` | Open task manager | `hypr/custom/keybinds.lua` |

---

## Other Tracked Configs

- `btop`, `fish`, `fontconfig`, `fuzzel`, `hypr`, `illogical-impulse`, `kde-material-you-colors`, `kitty`, `Kvantum`, `matugen`, `mpv`, `nvim`, `quickshell`, `starship.toml`, `wlogout`, `xdg-desktop-portal`
- App flags/theme files: `chrome-flags.conf`, `code-flags.conf`, `darklyrc`, `dolphinrc`, `kdeglobals`, `konsolerc`, `thorium-flags.conf`
