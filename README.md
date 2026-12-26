# Windows Good Shit

Windows shortcuts inspired by my experience with Hyprland and Cosmic.

| Shortcut | Action |
| --- | --- |
| `Win + Enter` | Opens Windows PowerShell in `%WINDIR%\System32` (not elevated). |
| `Win + Y` | Tiles visible, resizable windows on the current workspace in a grid on each monitor. Press again to retile; this is not automatic tiling. |
| `Win + B` | Opens your default browser (Edge if configured as the default). |
| `Win + 1` through `Win + 9` | Switches to the numbered workspace, creating it if needed. Removes the previous workspace if no windows are detected there. |
| `Win + Q` | Closes the active window and may force the process to exit if it does not respond. Save your work first. |

On first launch, the script labels up to nine existing virtual desktops `Workspace 1`, `Workspace 2`, and so on. These names keep shortcut numbers stable when desktops are removed. Do not rename them manually if you want the shortcuts to keep working.

## Installation

Follow [the setup guide](AGENTS.md) to install AutoHotkey v2 and the compatible VirtualDesktopAccessor DLL, start the script, and **enable it at every Windows sign-in**.

The DLL and the generated `settings.ini` are local-only files and are not distributed with this repository.
