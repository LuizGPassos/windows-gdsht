#Requires AutoHotkey v2.0 64-bit
#SingleInstance Force

api := Map()
try {
    lib := DllCall("LoadLibraryW", "Str", A_ScriptDir "\VirtualDesktopAccessor.dll", "Ptr")
    for name in ["GetDesktopCount", "GetCurrentDesktopNumber", "GetDesktopName", "SetDesktopName", "CreateDesktop", "GoToDesktopNumber", "RemoveDesktop", "GetWindowDesktopNumber", "IsPinnedWindow", "IsPinnedApp"] {
        addr := lib ? DllCall("GetProcAddress", "Ptr", lib, "AStr", name, "Ptr") : 0
        if !addr
            throw Error("DLL: " name)
        api[name] := addr
    }
    count := CallVD("GetDesktopCount")
    if count < 1 || CallVD("GetCurrentDesktopNumber") < 0
        throw Error("The DLL could not access virtual desktops on this Windows build.")
    if A_Args.Length && A_Args[1] = "--check" {
        Loop count
            DesktopName(A_Index - 1)
        ExitApp(0)
    }
    ; Seed the workspace numbers from the existing order only on first launch.
    settings := A_ScriptDir "\settings.ini"
    if !IniRead(settings, "Workspaces", "Initialized", 0) {
        Loop Min(count, 9)
            NameDesktop(A_Index - 1, SlotName(A_Index))
        IniWrite(1, settings, "Workspaces", "Initialized")
    }
    Loop 9
        Hotkey("#" A_Index, SwitchWorkspace.Bind(A_Index))
} catch as err {
    if A_Args.Length && A_Args[1] = "--check" {
        FileAppend(err.Message "`n", "**")
        ExitApp(1)
    }
    MsgBox(err.Message, "Windows Good Shit")
    ExitApp(1)
}

#Enter::Run('"' A_WinDir '\System32\WindowsPowerShell\v1.0\powershell.exe"', A_WinDir "\System32")
#y::TileWorkspace()
#b::OpenDefaultBrowser()

OpenDefaultBrowser() {
    ; Ask Windows for the executable registered for HTTPS URLs.
    chars := 32768
    path := Buffer(chars * 2, 0)
    result := DllCall("Shlwapi\AssocQueryStringW", "UInt", 0x1000,
        "UInt", 2, "Str", "https", "Ptr", 0, "Ptr", path, "UInt*", &chars, "Int")
    if result = 0 {
        try {
            Run('"' StrGet(path, "UTF-16") '"')
            return
        }
    }
    Run("https://www.google.com/")
}
#q::KillActiveApp()

KillActiveApp() {
    try {
        hwnd := WinExist("A")
        if !hwnd || WinGetClass(hwnd) ~= "^(Progman|WorkerW|Shell_TrayWnd|Shell_SecondaryTrayWnd)$"
            return
        if WinGetProcessName(hwnd) ~= "i)^(explorer|ApplicationFrameHost|ShellExperienceHost|StartMenuExperienceHost|SearchHost)\.exe$" {
            WinClose(hwnd)
            return
        }
        WinKill(hwnd)
    } catch as err {
        TrayTip(err.Message, "Windows Good Shit")
    }
}

CallVD(name, args*) {
    global api
    args.Push("Int")
    return DllCall(api[name], args*)
}

SlotName(slot) => "Workspace " slot

DesktopName(index) {
    bytes := Buffer(1024, 0)
    if CallVD("GetDesktopName", "Int", index, "Ptr", bytes, "UPtr", bytes.Size) < 0
        throw Error("Could not read the desktop name.")
    return StrGet(bytes, "UTF-8")
}

NameDesktop(index, name) {
    bytes := Buffer(StrPut(name, "UTF-8"))
    StrPut(name, bytes, "UTF-8")
    if CallVD("SetDesktopName", "Int", index, "Ptr", bytes) < 0
        throw Error("Could not assign the workspace number.")
}

SwitchWorkspace(slot, *) {
    Critical()
    try {
        source := CallVD("GetCurrentDesktopNumber")
        count := CallVD("GetDesktopCount")
        if source < 0 || source >= count
            throw Error("Could not identify the current desktop.")
        target := -1
        Loop count {
            if DesktopName(A_Index - 1) = SlotName(slot) {
                target := A_Index - 1
                break
            }
        }
        if source = target
            return
        empty := DesktopEmpty(source)
        if target < 0 {
            target := CallVD("CreateDesktop")
            if target < 0
                throw Error("Could not create the desktop.")
            NameDesktop(target, SlotName(slot))
        }
        if CallVD("GoToDesktopNumber", "Int", target) < 0
            throw Error("Could not switch desktops.")
        if empty {
            Loop 20 {
                if CallVD("GetCurrentDesktopNumber") = target
                    break
                Sleep(25)
            }
            if CallVD("GetCurrentDesktopNumber") = target && DesktopEmpty(source)
                CallVD("RemoveDesktop", "Int", source, "Int", target)
        }
    } catch as err {
        TrayTip(err.Message, "Windows Good Shit")
    }
}

TileWorkspace() {
    Critical()
    current := CallVD("GetCurrentDesktopNumber")
    if current < 0
        return
    areas := []
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &left, &top, &right, &bottom)
        areas.Push({left: left, top: top, right: right, bottom: bottom, windows: []})
    }
    for hwnd in WinGetList() {
        try {
            if CallVD("GetWindowDesktopNumber", "Ptr", hwnd) != current
                continue
            style := WinGetStyle(hwnd)
            ex := WinGetExStyle(hwnd)
            if !(style & 0x40000) || WinGetMinMax(hwnd) = -1
                continue
            if !(ex & 0x40000) && ((ex & 0x80) || DllCall("GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr"))
                continue
            WinGetPos(&x, &y, &w, &h, hwnd)
            best := 0
            overlap := -1
            for area in areas {
                score := Max(0, Min(x + w, area.right) - Max(x, area.left)) * Max(0, Min(y + h, area.bottom) - Max(y, area.top))
                if score > overlap
                    best := area, overlap := score
            }
            if best
                best.windows.Push(hwnd)
        }
    }
    for area in areas {
        count := area.windows.Length
        if !count
            continue
        columns := Ceil(Sqrt(count))
        rows := Ceil(count / columns)
        width := area.right - area.left
        height := area.bottom - area.top
        for i, hwnd in area.windows {
            row := (i - 1) // columns
            col := Mod(i - 1, columns)
            inRow := Min(columns, count - row * columns)
            x := area.left + Floor(col * width / inRow)
            y := area.top + Floor(row * height / rows)
            w := area.left + Floor((col + 1) * width / inRow) - x
            h := area.top + Floor((row + 1) * height / rows) - y
            try {
                if WinGetMinMax(hwnd) = 1
                    WinRestore(hwnd)
                WinMove(x, y, w, h, hwnd)
            }
        }
    }
}

DesktopEmpty(index) {
    DetectHiddenWindows(true)
    for hwnd in WinGetList() {
        if !DllCall("IsWindowVisible", "Ptr", hwnd, "Int")
            continue
        try {
            cls := WinGetClass(hwnd)
            if cls ~= "^(Progman|WorkerW|Shell_TrayWnd|Shell_SecondaryTrayWnd|DV2ControlHost|MultitaskingViewFrame)$"
                continue
            ex := WinGetExStyle(hwnd)
            if !(ex & 0x40000) && ((ex & 0x80) || DllCall("GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr"))
                continue
            if CallVD("GetWindowDesktopNumber", "Ptr", hwnd) != index
                continue
            if CallVD("IsPinnedWindow", "Ptr", hwnd) = 1 || CallVD("IsPinnedApp", "Ptr", hwnd) = 1
                continue
            return false
        } catch {
            if DllCall("IsWindow", "Ptr", hwnd, "Int")
                return false
        }
    }
    return true
}
