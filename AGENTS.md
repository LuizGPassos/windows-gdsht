# Fresh Windows setup for AI agents

**Required: install for the signed-in user and configure automatic launch at every Windows sign-in.** Do not report setup complete until both the Startup shortcut and the manual Start menu launcher exist and point to the installed script. Perform GUI-dependent work in the intended user's interactive Windows session, not as SYSTEM or as another user.

1. **Check compatibility.** Run `winver` and record the full Windows 11 build number (including the revision). Check **Settings → System → About → System type** for the PC architecture (x64 or ARM64). Read the [official VirtualDesktopAccessor release notes](https://github.com/Ciantic/VirtualDesktopAccessor/releases) for Windows build requirements and ensure the DLL matches the AutoHotkey process architecture. **An exact build-number match is not required.** If the build meets the stated requirements, use the official DLL and run the read-only check in step 4 before enabling startup. For example, release `2024-12-16-windows11` passed the read-only check on build `26300.10251`; that is a smoke-test result, not a guarantee of full compatibility. Do not download unofficial binaries or disable Windows protections.
2. **Install AutoHotkey v2, 64-bit.** Use `winget install --id AutoHotkey.AutoHotkey -e --scope user` or the [official installer](https://www.autohotkey.com/). Locate `AutoHotkey64.exe` and verify that it belongs to v2. A per-user WinGet install typically uses `%LOCALAPPDATA%\Programs\AutoHotkey\v2\AutoHotkey64.exe`.
3. **Install the files in a stable folder.** Create `%LOCALAPPDATA%\AtalhosDesktop`. Copy `atalhos.ahk` there from this repo and place the official `VirtualDesktopAccessor.dll` beside it. On upgrades, preserve any existing `settings.ini`; on a fresh PC, let the script generate it. Never commit the DLL, `.lnk` files, or local settings.
4. **Check DLL access before launch.** Open PowerShell as the intended user and run the block below. Set `$ahk` to the actual installed executable path if it differs. The check is read-only; normal first launch labels up to nine existing desktops. Do not run `--check` against the same script path while the live instance is running: single-instance mode can replace that instance.

   ```powershell
   $dir = Join-Path $env:LOCALAPPDATA 'AtalhosDesktop'
   $ahk = Join-Path $env:LOCALAPPDATA 'Programs\AutoHotkey\v2\AutoHotkey64.exe'
   $script = Join-Path $dir 'atalhos.ahk'
   $quotedScript = '"' + $script + '"'
   $check = Start-Process -FilePath $ahk -ArgumentList @('/ErrorStdOut', $quotedScript, '--check') -Wait -PassThru
   if ($check.ExitCode -ne 0) { throw 'Virtual desktop compatibility check failed.' }
   ```

   If the build is outside the release requirements, no matching DLL architecture is available, or the check fails, **stop before enabling startup**. Report the full Windows build, the PC architecture (x64 or ARM64), the DLL release if tested, and the exact error message. If no compatible DLL is available, offer to adapt the script to keep `Win + Enter`, `Win + B`, and `Win + Q` working without the DLL while disabling workspace shortcuts. That fallback is not implemented in the current script; do not treat DLL-free startup as a working installation.

5. **Always enable startup for this user.** In the same PowerShell session, create and verify the shortcut in the actual Startup folder (`shell:startup`). Use the executable as the target and the quoted script path as its argument, so this works even if `.ahk` file associations differ. Do not create a second shortcut if a previous one already points to the same installation; update or rename the old one instead.

   ```powershell
   $startup = [Environment]::GetFolderPath('Startup')
   $shortcutPath = Join-Path $startup 'Windows Good Shit.lnk'
   $shell = New-Object -ComObject WScript.Shell
   $shortcut = $shell.CreateShortcut($shortcutPath)
   $shortcut.TargetPath = $ahk
   $shortcut.Arguments = $quotedScript
   $shortcut.WorkingDirectory = $dir
   $shortcut.Save()
   if (!(Test-Path -LiteralPath $shortcutPath)) { throw 'Startup shortcut was not saved.' }
   $saved = $shell.CreateShortcut($shortcutPath)
   if ($saved.TargetPath -ne $ahk -or $saved.Arguments -ne $quotedScript) { throw 'Incorrect Startup shortcut.' }
   Start-Process -FilePath $shortcutPath
   ```

6. **Add a manual Start menu launcher.** Keep this separate from the Startup shortcut; it lets the user relaunch the script after exiting it from the AutoHotkey tray icon. In the same PowerShell session, create and verify the launcher with the following commands. Generate the `.lnk` locally; never commit it.

   ```powershell
   $programs = [Environment]::GetFolderPath('Programs')
   $launcherPath = Join-Path $programs 'Windows Good Shit.lnk'
   $launcher = $shell.CreateShortcut($launcherPath)
   $launcher.TargetPath = $ahk
   $launcher.Arguments = $quotedScript
   $launcher.WorkingDirectory = $dir
   $launcher.Description = 'Start or reload Windows Good Shit'
   $launcher.Save()
   if (!(Test-Path -LiteralPath $launcherPath)) { throw 'Start menu launcher was not saved.' }
   $saved = $shell.CreateShortcut($launcherPath)
   if ($saved.TargetPath -ne $ahk -or $saved.Arguments -ne $quotedScript) { throw 'Incorrect Start menu launcher.' }
   ```

7. **Verify with the user.** Confirm that searching the Start menu for **Windows Good Shit** launches the installed script. Test `Win + Enter` and `Win + B`; if Edge is desired, set it as the default browser in Windows Settings rather than hardcoding it. Switch to an unused workspace number, then leave it and verify with `Win + Tab` that the empty desktop was removed. On a disposable workspace with two resizable windows, test `Win + Y`, resize a shared border and release, swap the windows with `Win` + left-drag, and press `Win + Y` again to check restoration. Test `Win + Q` only on a disposable window. After the next sign-out and sign-in, verify the shortcuts work without manually launching the script. Do not sign the user out without asking.
