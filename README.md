# Windows Good Shit

A Windows 11 window-management layer that approximates the [COSMIC desktop](https://system76.com/cosmic/) workflow with AutoHotkey. It brings together numbered workspaces, automatic tiling that can be toggled per monitor, and predictable placement for new windows. The project grew out of my experience with Hyprland and COSMIC.

**It runs on top of Windows, not in place of it.** You can tile one monitor and leave another floating on the same virtual desktop. Unlike COSMIC's per-monitor workspaces, switching a native Windows virtual desktop still switches every monitor together.

## Keyboard and mouse shortcuts

| Shortcut | Action |
| --- | --- |
| `Win + Enter` | Opens Windows PowerShell in `%WINDIR%\System32` (not elevated). |
| `Win + Y` | Toggles tiling on the monitor under the pointer, for the current workspace. Other monitors are unchanged. |
| `Win + left-drag` | While tiled, drag a tiled window onto another tiled window and release to swap their slots. |
| `Win + Shift + Y` | Select the focused tile. Focus another tile and press again to swap them without dragging. |
| `Win + B` | Opens your default browser (Edge if configured as the default). |
| `Win + 1` through `Win + 9` | Switches to the numbered workspace, creating it if needed. Removes the previous workspace if no windows are detected there. |
| `Win + Q` | Sends `Alt + F4` to request a normal close without force-killing the app. |
| `Win + F` | Maximizes the focused window or restores its previous size and position if already maximized. |

On first launch, the script labels up to nine existing virtual desktops `Workspace 1`, `Workspace 2`, and so on. These names keep shortcut numbers stable when desktops are removed. Do not rename them manually if you want the shortcuts to keep working.

## Default window size

New resizable app windows follow the pointer: the script uses the monitor under it when it first detects the window. On a floating monitor, the window is centered at approximately 81% of the usable width and 85% of the usable height, excluding the taskbar. It is brought to the front and focused, but not pinned on top. On a tiled monitor, it joins the grid instead. Dialogs and fixed-size windows are skipped.

To use a different size on one monitor, add a `[WindowSizing]` section to your local `settings.ini` with `MonitorInterface` (the Windows monitor device interface path), `WidthPercent`, and `HeightPercent`. Restart the script to apply it. Other monitors keep the 81% × 85% default. The override also applies when centering windows opened while tiling was on.

## Tiling behavior

Each monitor can be tiled or floating on the same Windows virtual desktop. Put the pointer on a monitor and press `Win + Y` to toggle it independently. Tiling captures visible, resizable windows on that monitor; swaps stay on that monitor. Drag a shared border using the normal Windows resize gesture; neighboring tiles adjust when you release it. You can also hold `Win` and drag anywhere in a tiled window onto another tile to swap them. On a touchpad, hold `Win`, physically click and hold the touchpad, then drag and release. Tap-to-drag and other touchpad gestures depend on whether the driver exposes them as a held left button. If the script's tooltip does not appear, use `Win + Shift + Y` on each of the two tiles instead. Both adjustments preserve the original layout for restoration with `Win + Y`.

New windows join the grid if the monitor under the pointer is tiled. Otherwise they open centered and focused as usual. Restored windows rejoin on their existing monitor. Closing or minimizing one frees its slot and reflows the remaining tiles. Tiling stays enabled even if the current workspace becomes empty. Reflow resets the custom splits on affected monitors. When you toggle tiling off on a monitor, its windows that were already open before tiling return to their saved positions and sizes. Windows opened while tiled instead get the centered default size.

This is an AutoHotkey grid, not native compositor tiling. Neighboring windows resize after you release the border, not continuously during the drag. COSMIC's nested layouts, window stacks, and drag previews are not implemented. Apps that enforce minimum sizes may not fit perfectly.

## Installation

Follow [the setup guide](AGENTS.md) to install AutoHotkey v2 and the compatible VirtualDesktopAccessor DLL, start the script, **enable it at every Windows sign-in**, and add a **Windows Good Shit** Start menu launcher. Use the launcher to restart the script after exiting it from the AutoHotkey tray icon.

To update an existing installation, run `git pull`, copy the updated `atalhos.ahk` to `%LOCALAPPDATA%\AtalhosDesktop`, and search for **Windows Good Shit** in the Start menu and launch it to reload the script. Pulling alone does not update the installed copy. Keep your local DLL and `settings.ini`; neither is distributed with the repository.
