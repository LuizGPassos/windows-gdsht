# Fresh Windows setup for AI agents

**Required: install for the signed-in user and configure automatic launch at every Windows sign-in.** Do not report setup complete until the Startup shortcut exists and points to the installed script. Perform GUI-dependent work in the intended user's interactive Windows session, not as SYSTEM or as another user.

1. **Check compatibility.** Run `winver` to identify the Windows 11 build. Check the [VirtualDesktopAccessor release notes](https://github.com/Ciantic/VirtualDesktopAccessor/releases) for a DLL compatible with that build and with the AutoHotkey process architecture. Stop if you cannot find a compatible release; do not download an unofficial binary or disable Windows protections.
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

6. **Verify with the user.** Test `Win + Enter` and `Win + B`; if Edge is desired, set it as the default browser in Windows Settings rather than hardcoding it. Switch to an unused workspace number, then leave it and verify with `Win + Tab` that the empty desktop was removed. Test `Win + Q` only on a disposable window. After the next sign-out and sign-in, verify the shortcuts work without manually launching the script. Do not sign the user out without asking.
