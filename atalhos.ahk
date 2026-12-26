#Requires AutoHotkey v2.0 64-bit
#SingleInstance Force

api := Map()
tileLayouts := Map()
tileDrag := false
tilePick := false
seenWindows := Map()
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
    windowSizing := ReadWindowSizing(settings)
    if !IniRead(settings, "Workspaces", "Initialized", 0) {
        Loop Min(count, 9)
            NameDesktop(A_Index - 1, SlotName(A_Index))
        IniWrite(1, settings, "Workspaces", "Initialized")
    }
    Loop 9
        Hotkey("#" A_Index, SwitchWorkspace.Bind(A_Index))
    moveCallback := CallbackCreate(OnMoveSizeEnd, , 7)
    moveHook := DllCall("SetWinEventHook", "UInt", 0xB, "UInt", 0xB, "Ptr", 0,
        "Ptr", moveCallback, "UInt", 0, "UInt", 0, "UInt", 0, "Ptr")
    OnExit(CleanupTiling)
    InstallKeybdHook()
    SetTimer(WatchTileDrag, 15)
    SeedExistingWindows()
    SetTimer(RefreshWorkspaceWindows, 350)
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
#+y::PickOrSwapTile()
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
#q::Send("!{F4}")
#f::ToggleMaximize()

ToggleMaximize() {
    try {
        hwnd := WinExist("A")
        if !hwnd
            return
        if WinGetMinMax(hwnd) = 1
            WinRestore(hwnd)
        else if WinGetStyle(hwnd) & 0x10000 ; WS_MAXIMIZEBOX
            WinMaximize(hwnd)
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

TileKey(current) {
    name := DesktopName(current)
    return name != "" ? "name:" name : "index:" current
}

TileWorkspace() {
    global tileLayouts
    Critical()
    current := CallVD("GetCurrentDesktopNumber")
    if current < 0
        return
    key := TileKey(current)
    layout := tileLayouts.Get(key, false)
    if !layout
        layout := {areas: MonitorAreas(), original: Map(), applied: Map()}
    area := PointerMonitor(layout.areas)
    if !area
        return
    if area.enabled {
        area.enabled := false
        RestoreLayout(layout, area)
        area.windows := []
        for other in layout.areas {
            if other.enabled
                return
        }
        tileLayouts.Delete(key)
        return
    }
    area.enabled := true
    tileLayouts[key] := layout
    SyncTiles(layout, EligibleWindows(current), false)
}

MonitorAreas() {
    areas := []
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &left, &top, &right, &bottom)
        MonitorGet(A_Index, &screenLeft, &screenTop, &screenRight, &screenBottom)
        areas.Push({index: A_Index, left: left, top: top, right: right, bottom: bottom,
            screenLeft: screenLeft, screenTop: screenTop, screenRight: screenRight,
            screenBottom: screenBottom, windows: [], dirty: false, enabled: false})
    }
    return areas
}

SeedExistingWindows() {
    global seenWindows
    DetectHiddenWindows(true)
    for hwnd in WinGetList() {
        if DllCall("IsWindowVisible", "Ptr", hwnd, "Int") {
            try seenWindows[hwnd] := WinGetPID(hwnd)
        }
    }
    DetectHiddenWindows(false)
}

RefreshWorkspaceWindows() {
    global tileLayouts, tileDrag, seenWindows
    Critical()
    if tileDrag
        return
    try {
        current := CallVD("GetCurrentDesktopNumber")
        if current < 0
            return
        eligible := EligibleWindows(current)
        if tileLayouts.Count && (layout := tileLayouts.Get(TileKey(current), false)) {
            SyncTiles(layout, eligible, true)
        } else {
            foreground := 0
            for hwnd, pid in eligible {
                if seenWindows.Get(hwnd, 0) = pid
                    continue
                seenWindows[hwnd] := pid
                try {
                    CenterWindow(hwnd, true)
                    ; WinGetList returns windows in front-to-back order.
                    if !foreground
                        foreground := hwnd
                }
            }
            if foreground
                try WinActivate(foreground)
        }
    }
}

EligibleWindows(current) {
    eligible := Map()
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
            eligible[hwnd] := WinGetPID(hwnd)
        }
    }
    return eligible
}

SyncTiles(layout, eligible, defaultForNew) {
    global seenWindows
    foreground := 0
    placed := Map()
    for area in layout.areas {
        kept := []
        for hwnd in area.windows {
            if eligible.Has(hwnd) && layout.original[hwnd].pid = eligible[hwnd] {
                kept.Push(hwnd)
                placed[hwnd] := true
            }
        }
        area.dirty := kept.Length != area.windows.Length
        area.windows := kept
    }
    expired := []
    for hwnd, info in layout.original {
        if !SameWindow(layout, hwnd)
            expired.Push(hwnd)
    }
    for hwnd in expired
        layout.original.Delete(hwnd)
    for hwnd, pid in eligible {
        if placed.Has(hwnd)
            continue
        try {
            isNew := defaultForNew && seenWindows.Get(hwnd, 0) != pid && !layout.original.Has(hwnd)
            existing := layout.original.Get(hwnd, false)
            best := existing ? existing.area : (isNew ? PointerMonitor(layout.areas) : false)
            if !best
                best := WindowMonitor(hwnd, layout.areas)
            if !best
                continue
            if !best.enabled {
                if isNew {
                    seenWindows[hwnd] := pid
                    CenterWindow(hwnd, false, best)
                    if !foreground
                        foreground := hwnd
                }
                continue
            }
            if !layout.original.Has(hwnd) {
                placement := Buffer(44, 0)
                NumPut("UInt", placement.Size, placement)
                if !DllCall("GetWindowPlacement", "Ptr", hwnd, "Ptr", placement, "Int")
                    continue
                layout.original[hwnd] := {placement: placement, pid: pid,
                    centerOnRestore: isNew, area: best}
                seenWindows[hwnd] := pid
            }
            best.windows.Push(hwnd)
            best.dirty := true
        }
    }
    for area in layout.areas {
        if !area.dirty
            continue
        if area.windows.Length {
            area.columns := Ceil(Sqrt(area.windows.Length))
            rows := Ceil(area.windows.Length / area.columns)
            area.x := EvenEdges(area.left, area.right, area.columns)
            area.y := EvenEdges(area.top, area.bottom, rows)
        }
        ApplyLayout(layout, area)
    }
    if foreground
        try WinActivate(foreground)
}

WindowMonitor(hwnd, areas) {
    WinGetPos(&x, &y, &w, &h, hwnd)
    best := false
    overlap := -1
    for area in areas {
        score := Max(0, Min(x + w, area.right) - Max(x, area.left)) * Max(0, Min(y + h, area.bottom) - Max(y, area.top))
        if score > overlap
            best := area, overlap := score
    }
    return best
}

ReadWindowSizing(settings) {
    section := "WindowSizing"
    monitor := IniRead(settings, section, "MonitorInterface", "")
    width := IniRead(settings, section, "WidthPercent", "")
    height := IniRead(settings, section, "HeightPercent", "")
    if monitor = "" || !IsNumber(width) || !IsNumber(height)
        return false
    if width < 1 || width > 100 || height < 1 || height > 100
        return false
    return {monitor: monitor, width: width / 100, height: height / 100}
}

MonitorInterface(index) {
    name := MonitorGetName(index)
    ; DISPLAY_DEVICEW with EDD_GET_DEVICE_INTERFACE_NAME returns the monitor's PnP interface.
    device := Buffer(840, 0)
    Loop {
        NumPut("UInt", device.Size, device)
        if !DllCall("EnumDisplayDevicesW", "Str", name, "UInt", A_Index - 1, "Ptr", device, "UInt", 1, "Int")
            return ""
        if NumGet(device, 324, "UInt") & 1 ; DISPLAY_DEVICE_ACTIVE
            return StrGet(device.Ptr + 328, 128, "UTF-16")
    }
}

CenteredWindowSize(area) {
    global windowSizing
    widthRatio := 0.81, heightRatio := 0.85
    if windowSizing && MonitorInterface(area.index) = windowSizing.monitor
        widthRatio := windowSizing.width, heightRatio := windowSizing.height
    return {width: Round((area.right - area.left) * widthRatio),
        height: Round((area.bottom - area.top) * heightRatio)}
}

PointerMonitor(areas) {
    point := Buffer(8)
    if !DllCall("GetCursorPos", "Ptr", point, "Int")
        return false
    x := NumGet(point, 0, "Int"), y := NumGet(point, 4, "Int")
    for area in areas {
        if x >= area.screenLeft && x < area.screenRight && y >= area.screenTop && y < area.screenBottom
            return area
    }
    return false
}

CenterWindow(hwnd, followPointer := false, area := false) {
    if !area {
        areas := MonitorAreas()
        area := followPointer ? PointerMonitor(areas) : false
        if !area
            area := WindowMonitor(hwnd, areas)
    }
    if !area || WinGetMinMax(hwnd) = -1
        return
    if WinGetMinMax(hwnd) = 1
        WinRestore(hwnd)
    size := CenteredWindowSize(area)
    width := size.width, height := size.height
    x := area.left + Floor((area.right - area.left - width) / 2)
    y := area.top + Floor((area.bottom - area.top - height) / 2)
    WinMove(x, y, width, height, hwnd)
}

EvenEdges(start, end, count) {
    edges := []
    Loop count + 1
        edges.Push(start + Round((A_Index - 1) * (end - start) / count))
    return edges
}

SameWindow(layout, hwnd) {
    try return layout.original.Has(hwnd) && WinGetPID(hwnd) = layout.original[hwnd].pid
    return false
}

RestoreLayout(layout, onlyArea := false) {
    global seenWindows
    removed := []
    for hwnd, info in layout.original {
        if onlyArea && info.area != onlyArea
            continue
        removed.Push(hwnd)
        if !SameWindow(layout, hwnd)
            continue
        if info.centerOnRestore {
            try {
                if WinGetMinMax(hwnd) = -1 {
                    if seenWindows.Has(hwnd)
                        seenWindows.Delete(hwnd)
                } else {
                    CenterWindow(hwnd, false, info.area)
                }
            }
        } else {
            DllCall("SetWindowPlacement", "Ptr", hwnd, "Ptr", info.placement, "Int")
        }
    }
    for hwnd in removed {
        layout.original.Delete(hwnd)
        if layout.applied.Has(hwnd)
            layout.applied.Delete(hwnd)
    }
}

CleanupTiling(*) {
    global tileLayouts, moveHook
    if moveHook
        DllCall("UnhookWinEvent", "Ptr", moveHook)
    for key, layout in tileLayouts
        RestoreLayout(layout)
}

TileCell(area, index) {
    row := (index - 1) // area.columns + 1
    col := Mod(index - 1, area.columns) + 1
    right := index = area.windows.Length ? area.x.Length : col + 1
    return {row: row, col: col, right: right}
}

ApplyLayout(layout, area) {
    stale := []
    for hwnd, info in layout.applied {
        if info.area = area
            stale.Push(hwnd)
    }
    for hwnd in stale
        layout.applied.Delete(hwnd)
    for i, hwnd in area.windows {
            if !SameWindow(layout, hwnd)
                continue
            cell := TileCell(area, i)
            x := area.x[cell.col], y := area.y[cell.row]
            try {
                if WinGetMinMax(hwnd) = -1
                    continue
                if WinGetMinMax(hwnd) = 1
                    WinRestore(hwnd)
                WinMove(x, y, area.x[cell.right] - x, area.y[cell.row + 1] - y, hwnd)
                WinGetPos(&x, &y, &w, &h, hwnd)
                layout.applied[hwnd] := {area: area, index: i, x: x, y: y, w: w, h: h}
            }
    }
}

ActiveTileLayout() {
    global tileLayouts
    current := CallVD("GetCurrentDesktopNumber")
    return current < 0 ? false : tileLayouts.Get(TileKey(current), false)
}

OnMoveSizeEnd(hook, event, hwnd, objectId, childId, threadId, eventTime) {
    if hwnd && !objectId && !childId
        SetTimer(AdjustTile.Bind(hwnd), -50)
}

AdjustTile(hwnd) {
    Critical()
    try {
        layout := ActiveTileLayout()
        if !layout || !layout.applied.Has(hwnd) || !SameWindow(layout, hwnd) || WinGetMinMax(hwnd) != 0
            return
        previous := layout.applied[hwnd]
        WinGetPos(&x, &y, &w, &h, hwnd)
        if x = previous.x && y = previous.y && w = previous.w && h = previous.h
            return
        area := previous.area
        cell := TileCell(area, previous.index)
        if w != previous.w
            AdjustEdge(area.x, cell.col, cell.right, x - previous.x, x + w - previous.x - previous.w, 160)
        if h != previous.h
            AdjustEdge(area.y, cell.row, cell.row + 1, y - previous.y, y + h - previous.y - previous.h, 120)
        ApplyLayout(layout, area)
    }
}

AdjustEdge(edges, first, last, firstDelta, lastDelta, minSize) {
    if Abs(firstDelta) > Abs(lastDelta)
        index := first, delta := firstDelta
    else
        index := last, delta := lastDelta
    if !delta || index <= 1 || index >= edges.Length
        return
    low := edges[index - 1] + minSize
    high := edges[index + 1] - minSize
    if low <= high
        edges[index] := Max(low, Min(high, edges[index] + delta))
}

; Accept a normal left-button event, with a state-polling fallback for touchpads.
~*LButton::BeginTileDrag()

ButtonDown(vk) => !!(DllCall("GetAsyncKeyState", "Int", vk, "Short") & 0x8000)

TileAtPointer(layout) {
    MouseGetPos(,, &hwnd)
    if layout.applied.Has(hwnd) && SameWindow(layout, hwnd)
        return hwnd
    point := Buffer(8)
    if !DllCall("GetCursorPos", "Ptr", point, "Int")
        return 0
    x := NumGet(point, 0, "Int"), y := NumGet(point, 4, "Int")
    for hwnd, rect in layout.applied {
        if x >= rect.x && x < rect.x + rect.w && y >= rect.y && y < rect.y + rect.h
            && SameWindow(layout, hwnd) && WinGetMinMax(hwnd) != -1
            return hwnd
    }
    return 0
}

TileSlotAtPointer(layout) {
    point := Buffer(8)
    if !DllCall("GetCursorPos", "Ptr", point, "Int")
        return 0
    x := NumGet(point, 0, "Int"), y := NumGet(point, 4, "Int")
    ; Use the layout's fixed cells, not the HWND under a captured mouse or tooltip.
    for area in layout.areas {
        for index, hwnd in area.windows {
            cell := TileCell(area, index)
            if x >= area.x[cell.col] && x < area.x[cell.right]
                && y >= area.y[cell.row] && y < area.y[cell.row + 1]
                && layout.applied.Has(hwnd) && SameWindow(layout, hwnd)
                return hwnd
        }
    }
    return 0
}

BeginTileDrag() {
    global tileDrag
    Critical()
    if tileDrag || !(ButtonDown(0x5B) || ButtonDown(0x5C))
        return
    try {
        layout := ActiveTileLayout()
        if !layout || !(source := TileAtPointer(layout))
            return
        tileDrag := {layout: layout, source: source}
        ToolTip("Windows Good Shit: release over another tile to swap")
    }
}

WatchTileDrag() {
    global tileDrag, tileLayouts
    static wasDown := false
    if !tileDrag && !tileLayouts.Count {
        wasDown := false
        return
    }
    down := ButtonDown(0x01)
    if down && !wasDown && !tileDrag
        BeginTileDrag()
    else if !down && tileDrag
        EndTileDrag()
    wasDown := down
}

EndTileDrag() {
    global tileDrag
    Critical()
    drag := tileDrag
    tileDrag := false
    ToolTip()
    if !drag
        return
    layout := drag.layout
    source := drag.source
    if ActiveTileLayout() != layout
        return
    SwapTileWindows(layout, source, TileSlotAtPointer(layout))
}

PickOrSwapTile() {
    global tilePick
    Critical()
    layout := ActiveTileLayout()
    hwnd := WinExist("A")
    if !layout || !layout.applied.Has(hwnd)
        return
    if !tilePick || tilePick.layout != layout {
        tilePick := {layout: layout, hwnd: hwnd}
        TrayTip("Focus another tiled window and press Win + Shift + Y again.", "Tile selected")
        return
    }
    source := tilePick.hwnd
    tilePick := false
    SwapTileWindows(layout, source, hwnd)
}

SwapTileWindows(layout, source, target) {
    if !target || source = target || !layout.applied.Has(target)
        return
    if !layout.applied.Has(source) || !SameWindow(layout, source) || !SameWindow(layout, target)
        return
    from := layout.applied[source]
    to := layout.applied[target]
    if from.area != to.area
        return
    from.area.windows[from.index] := target
    to.area.windows[to.index] := source
    ApplyLayout(layout, from.area)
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
