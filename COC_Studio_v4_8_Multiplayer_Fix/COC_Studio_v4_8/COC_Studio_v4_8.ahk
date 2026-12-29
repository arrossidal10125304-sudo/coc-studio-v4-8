#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn
#Include "%A_ScriptDir%\OCR.ahk"  ; library harus berada di folder yang sama

; COC Studio v4.8 - AutoHotkey v2; screen calibration: 1919x1079.
; This is a prototype: test with DRY RUN before enabling clicks.
CoordMode("Mouse", "Screen")
CoordMode("Pixel", "Screen")
SetTitleMatchMode(2)

; Shared state and GUI controls.
global Running := false, Busy := false, DryRun := true, GameHwnd := 0
global RefW := 1919, RefH := 1079, Attacks := 0, Unknown := 0
global MaxUnknown := 20, GoldMin := 800000, ElixirMin := 800000, DarkMin := 15000
global Profile := [], ProfilesDir := A_ScriptDir "\profiles"
global CurrentProfile := "Default", ProfilePath := ProfilesDir "\Default.ini"
global KeyLimits := Map("1",25,"2",19,"3",1,"4",1,"5",1,"q",1,"w",1,"e",1,"r",1,"a",11,"s",1,"d",2)
global KeyOrder := ["1","2","3","4","5","q","w","e","r","a","s","d"]
global KeyDescriptions := ["1 - Pasukan 1", "2 - Pasukan 2", "3 - Siege/Unit 3", "4 - Pasukan 4", "5 - Pasukan 5", "q - Hero 1", "w - Hero 2", "e - Hero 3", "r - Hero 4", "a - Spell 1", "s - Spell 2", "d - Spell 3"]
global LogPath := A_ScriptDir "\COC_Studio.log"
global MainGui, EditorGui := 0, Pic := 0, MarkerControls := []
global TxtStatus, TxtWindow, TxtCounter, TxtLoot, BtnStart, BtnStop
global EdGold, EdElixir, EdDark, CkDry, CkFull, CkDark
global StepList, KeyChoice, CountInput, DelayInput, PointInfo
global LimitInput, LimitSummary, ProfileLabel, MovePointNext := false
global CurrentEditorKey := "1"
global LastState := "", LastStateAt := 0
global RecoveryNotified := false, VillageVisualHits := 0

; Format aksi v4: key, x, y, count, delay, mode (deploy / ability).
; Profil awal kosong agar tidak menekan titik contoh yang mungkin ilegal.
try DirCreate(ProfilesDir)
catch {
    MsgBox("Tidak dapat membuat folder profil. Periksa izin tulis pada folder aplikasi.", "COC Studio v4.8")
    ExitApp()
}
LoadProfile()

MainGui := Gui("+MinSize553x622", "COC STUDIO 4.8 | CONTROL CENTER")
MainGui.BackColor := "F2F5FA"
MainGui.SetFont("s10 c19324A", "Segoe UI")
MainGui.SetFont("s16 bold c17365C")
MainGui.AddText("x20 y14 w505 h35", "COC STUDIO  /  Control Center v4.8")
MainGui.SetFont("s9 norm c596A80")
MainGui.AddText("x21 y51 w505 h22", "F8 Pilih Game     |     F1 Mulai     |     F2 Stop     |     Ctrl+Alt+Esc Keluar")
MainGui.SetFont("s10 c25354D")
TxtWindow := MainGui.AddText("x20 y82 w510 h38", "Game: belum dipilih")
MainGui.SetFont("s10 bold c17365C")
MainGui.AddText("x20 y125 w505 h22", "01   TARGET LOOT")
MainGui.SetFont("s9 norm c34465F")
MainGui.AddText("x20 y157 w155 h20", "Gold minimum")
MainGui.AddText("x198 y157 w155 h20", "Elixir minimum")
MainGui.AddText("x375 y157 w145 h20", "Dark minimum")
EdGold := MainGui.AddEdit("x20 y179 w158 h29 Number", String(GoldMin))
EdElixir := MainGui.AddEdit("x198 y179 w158 h29 Number", String(ElixirMin))
EdDark := MainGui.AddEdit("x375 y179 w158 h29 Number", String(DarkMin))
CkDark := MainGui.AddCheckBox("x20 y216 w345 h24 Checked", "Ikutkan Dark: Gold ATAU Elixir ATAU Dark memenuhi batas")
MainGui.SetFont("s10 bold c17365C")
MainGui.AddText("x20 y254 w505 h22", "02   PENGAMAN & MODE UJI")
MainGui.SetFont("s9 norm c34465F")
CkFull := MainGui.AddCheckBox("x20 y283 w490 h24 Checked", "Cek kapasitas pasukan penuh sebelum Attack")
CkDry := MainGui.AddCheckBox("x20 y313 w490 h24 Checked", "DRY RUN — deteksi layar tanpa klik game")
MainGui.SetFont("s10 bold c17365C")
MainGui.AddText("x20 y351 w505 h22", "03   MONITORING")
MainGui.SetFont("s9 norm c34465F")
TxtStatus := MainGui.AddText("x20 y381 w510 h42", "Status: Siap untuk kalibrasi")
TxtLoot := MainGui.AddText("x20 y428 w510 h25", "Loot terakhir: —")
TxtCounter := MainGui.AddText("x20 y458 w510 h25", "Serangan: 0")
MainGui.SetFont("s9 norm c19324A")
MainGui.AddButton("x20 y498 w120 h35", "Pilih Game (F8)").OnEvent("Click", BindGame)
MainGui.AddButton("x148 y498 w173 h35", "Editor Pasukan & Hero").OnEvent("Click", OpenEditor)
BtnStart := MainGui.AddButton("x329 y498 w99 h35", "Start F1")
BtnStop := MainGui.AddButton("x436 y498 w97 h35 Disabled", "Stop F2")
BtnStart.OnEvent("Click", StartBot)
BtnStop.OnEvent("Click", StopBot)
MainGui.AddButton("x20 y543 w245 h31", "Diagnosa layar (OCR)").OnEvent("Click", DiagnoseScreen)
MainGui.AddButton("x276 y543 w257 h31", "Buka log aktivitas").OnEvent("Click", OpenLog)
MainGui.SetFont("s8 c667890")
MainGui.AddText("x20 y581 w515 h32", "Satu resource cukup. UNKNOWN: cek ulang tanpa klik. F2: stop manual.")
MainGui.OnEvent("Close", (*) => ExitApp())
MainGui.Show("w553 h622 Center")

F8::BindGame()
F1::StartBot()
F2::StopBot()
^!Esc::ExitApp()

Log(msg) {
    global LogPath
    try FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") " | " msg "`n", LogPath, "UTF-8")
}
SetBotStatus(msg) {
    global TxtStatus
    TxtStatus.Text := "Status: " msg
    Log(msg)
}

BindGame(*) {
    global Running, MainGui
    if Running {
        SetBotStatus("Stop dahulu sebelum memilih game")
        return
    }
    hwnd := WinGetID("A")
    if !hwnd || hwnd = MainGui.Hwnd {
        SetBotStatus("Dalam 3 detik, klik jendela game untuk dipilih")
        SetTimer(CaptureGameWindow, -3000)
        return
    }
    CaptureGameWindow()
}
CaptureGameWindow(*) {
    global GameHwnd, Running, MainGui, EditorGui, TxtWindow
    if Running
        return
    hwnd := WinGetID("A")
    if !hwnd || hwnd = MainGui.Hwnd || (IsObject(EditorGui) && hwnd = EditorGui.Hwnd) {
        SetBotStatus("Game belum aktif. Aktifkan game dan tekan F8")
        return
    }
    try {
        WinGetClientPos(&cx, &cy, &cw, &ch, "ahk_id " hwnd)
        if cw < 800 || ch < 500
            throw Error("Jendela game terlalu kecil")
        GameHwnd := hwnd
        TxtWindow.Text := "Game: " WinGetTitle("ahk_id " hwnd) " (" cw "x" ch ")"
        SetBotStatus("Game dipilih. Pastikan layar game tidak memiliki letterbox")
    } catch as e {
        SetBotStatus("Gagal memilih game: " e.Message)
    }
}


ShowControlCenter() {
    global MainGui
    ; Do not focus / cover the game until a cycle is fully stopped.
    try MainGui.Show("NA")
}
HideControlCenter() {
    global MainGui, EditorGui
    ; Hide both overlays to prevent OCR reading our own application labels.
    try MainGui.Hide()
    if IsObject(EditorGui)
        try EditorGui.Hide()
}

OpenLog(*) {
    global LogPath
    if !FileExist(LogPath) {
        MsgBox("Belum ada catatan log.", "Log aktivitas")
        return
    }
    Run('notepad.exe "' LogPath '"')
}

DiagnoseScreen(*) {
    global GameHwnd, Running, Busy
    if Busy || Running {
        SetBotStatus("Hentikan proses sebelum mendiagnosis layar")
        return
    }
    if !GameHwnd || !WinExist("ahk_id " GameHwnd) {
        SetBotStatus("Pilih game menggunakan F8 dahulu")
        return
    }
    ; IMPORTANT: OCR.FromRect reads the visible desktop, not an unobscured
    ; emulator framebuffer. Hiding our GUI prevents reading its labels.
    HideControlCenter()
    try {
        Sleep(350)
        WinActivate("ahk_id " GameHwnd)
        WinWaitActive("ahk_id " GameHwnd,, 2)
        if !WinActive("ahk_id " GameHwnd)
            throw Error("Game tidak menjadi jendela aktif")
        Running := true
        Sleep(220)
        state := DetectState()
        timerText := ReadText(690, 0, 535, 125)
        lootText := ReadText(10, 40, 300, 220)
        rightText := ReadText(1520, 690, 390, 215)
        leftText := ReadText(0, 690, 450, 185)
        Log("DIAG MATCH_VISUAL=" IsMatchVisual() " STATE=" state " TIMER=" CleanDiagnostic(timerText) " LOOT=" CleanDiagnostic(lootText) " RIGHT=" CleanDiagnostic(rightText) " LEFT=" CleanDiagnostic(leftText))
        SetBotStatus("Diagnosa: " state " — detail tersimpan di log")
    } catch as diagFailure {
        SetBotStatus("Diagnosa gagal: " diagFailure.Message)
    } finally {
        Running := false
        ShowControlCenter()
    }
}
CleanDiagnostic(s) {
    s := RegExReplace(s, "[\r\n]+", " ")
    return SubStr(s, 1, 180)
}

GameOK() {
    global Running, GameHwnd
    return Running && GameHwnd && WinExist("ahk_id " GameHwnd) && WinActive("ahk_id " GameHwnd)
}
At(x, y) {
    global GameHwnd, RefW, RefH
    WinGetClientPos(&cx, &cy, &cw, &ch, "ahk_id " GameHwnd)
    return [Round(cx+x*cw/RefW), Round(cy+y*ch/RefH)]
}
GameRegion(x, y, w, h) {
    global GameHwnd, RefW, RefH
    WinGetClientPos(&cx, &cy, &cw, &ch, "ahk_id " GameHwnd)
    return [Round(cx+x*cw/RefW), Round(cy+y*ch/RefH), Max(1,Round(w*cw/RefW)), Max(1,Round(h*ch/RefH))]
}
Wait(ms) {
    stopTime := A_TickCount + ms
    while A_TickCount < stopTime {
        if !GameOK()
            return false
        Sleep(Min(60, Max(1,stopTime-A_TickCount)))
    }
    return GameOK()
}
GameClick(x,y) {
    global DryRun, RefW, RefH
    if !GameOK() || x < 0 || x >= RefW || y < 0 || y >= RefH
        return false
    if DryRun {
        Log("DRY CLICK " x "," y)
        return Wait(100)
    }
    p := At(x,y)
    MouseMove(p[1],p[2],2)
    if !GameOK()
        return false
    Click(p[1],p[2])
    return Wait(130)
}
GameKey(key) {
    global DryRun
    if !GameOK()
        return false
    if DryRun {
        Log("DRY KEY " key)
        return Wait(100)
    }
    ; Kirim keydown + keyup eksplisit agar tombol Q/W/E/R terbaca.
    SendEvent("{" key " down}")
    Sleep(70)
    SendEvent("{" key " up}")
    return Wait(220)
}
ReadText(x,y,w,h) {
    try {
        if !GameOK()
            return ""
        r := GameRegion(x,y,w,h)
        return Trim(OCR.FromRect(r[1],r[2],r[3],r[4]).Text)
    } catch as e {
        Log("OCR ERROR " e.Message)
        return ""
    }
}
; OCR must never interpret unreadable text as zero resources.
; Two distinct ROI crops are attempted only when the first crop is unusable.
ParseNumber(s) {
    ; OCR text can contain digit-grouping spaces, or O/o confused with zero.
    s := StrReplace(StrReplace(s, "O", "0"), "o", "0")
    s := RegExReplace(s, "[^0-9]", "")
    if s = "" || StrLen(s) > 8
        return -1
    value := Integer(s)
    return value >= 0 && value <= 5000000 ? value : -1
}
ReadLootValue(kind) {
    ; Reference canvas 1919x1079; intentionally exclude 'Available Loot'
    ; from the numeric Gold region. Keep two crops per field for OCR failures.
    switch kind {
        case "gold":
            roi := [65, 106, 160, 49], alternative := [84, 112, 135, 38]
        case "elixir":
            roi := [65, 155, 160, 49], alternative := [84, 164, 135, 38]
        case "dark":
            roi := [65, 205, 160, 49], alternative := [84, 214, 135, 38]
        default:
            return -1
    }
    raw := ReadText(roi[1], roi[2], roi[3], roi[4])
    result := ParseNumber(raw)
    if result >= 0 {
        Log("LOOT OCR " kind " raw=" CleanDiagnostic(raw) " parsed=" result)
        return result
    }
    raw2 := ReadText(alternative[1], alternative[2], alternative[3], alternative[4])
    result2 := ParseNumber(raw2)
    Log("LOOT OCR " kind " raw=" CleanDiagnostic(raw) " fallback=" CleanDiagnostic(raw2) " parsed=" result2)
    return result2
}
ReadStableLoot(kind) {
    first := ReadLootValue(kind)
    if !Wait(250)
        return -1
    second := ReadLootValue(kind)
    if first < 0 || second < 0 || Abs(first-second) > Max(3000, Max(first, second)*0.03) {
        Log("LOOT UNSTABLE " kind " first=" first " second=" second)
        return -1
    }
    return second
}
CheckLoot() {
    global TxtLoot, GoldMin, ElixirMin, DarkMin, CkDark
    ; OR: satu resource yang terbaca stabil dan memenuhi batas sudah cukup.
    ; OCR lainnya tidak wajib jika sudah ditemukan satu yang memenuhi.
    gold := ReadStableLoot("gold")
    if gold >= 0 && gold >= GoldMin {
        TxtLoot.Text := "Loot: Gold " gold " (MEMENUHI); Elixir/Dark tidak diperlukan"
        Log("LOOT DECISION MATCH gold OR: " gold " >= " GoldMin)
        return "MATCH"
    }
    elixir := ReadStableLoot("elixir")
    if elixir >= 0 && elixir >= ElixirMin {
        TxtLoot.Text := "Loot: Gold " gold " | Elixir " elixir " (MEMENUHI)"
        Log("LOOT DECISION MATCH elixir OR: " elixir " >= " ElixirMin)
        return "MATCH"
    }
    dark := -1
    if CkDark.Value {
        dark := ReadStableLoot("dark")
        if dark >= 0 && dark >= DarkMin {
            TxtLoot.Text := "Loot: Gold " gold " | Elixir " elixir " | Dark " dark " (MEMENUHI)"
            Log("LOOT DECISION MATCH dark OR: " dark " >= " DarkMin)
            return "MATCH"
        }
    }
    TxtLoot.Text := "Loot: Gold " gold " | Elixir " elixir " | Dark " (CkDark.Value ? dark : "tidak aktif")
    ; Jangan Next jika salah satu resource aktif tidak terbaca.
    if gold < 0 || elixir < 0 || (CkDark.Value && dark < 0) {
        Log("LOOT DECISION INVALID/UNCERTAIN OR gold=" gold " elixir=" elixir " dark=" dark)
        return "INVALID"
    }
    Log("LOOT DECISION SKIP OR: tidak ada resource yang memenuhi batas")
    return "SKIP"
}

; Desa utama punya tombol Battle KUNING pada kiri bawah. OCR saja sering
; gagal saat animasi/efek. Warna pada tiga titik tombol menjadi bukti
; independen; bukan alasan melakukan klik pada layar UNKNOWN.
IsVillageVisual() {
    if !GameOK()
        return false
    for pt in [[45,980],[90,950],[90,1010]] {
        p := At(pt[1], pt[2])
        try rgb := PixelGetColor(p[1], p[2], "RGB")
        catch
            return false
        r := (rgb >> 16) & 255
        g := (rgb >> 8) & 255
        b := rgb & 255
        if !(r >= 185 && g >= 135 && b <= 145 && r > b*1.7)
            return false
    }
    return true
}

; Multiplayer current UI (1920x1080): the LEFT orange "Find a Match"
; button is around x=80..455, y=700..815. Ranked Battle on the right
; may change independently, so it is NOT required for recognition.
; Multiple color samples avoid relying solely on stylized OCR lettering.
; Do not infer a Match from a single yellow pixel.
IsMatchVisual() {
    if !GameOK()
        return false
    ; Samples deliberately stay inside solid fill, away from text/icons.
    matches := 0
    for pt in [[140,755], [270,755], [340,755], [140,790], [340,790]] {
        pos := At(pt[1], pt[2])
        try sampledColor := PixelGetColor(pos[1], pos[2], "RGB")
        catch
            return false
        redPart := (sampledColor >> 16) & 255
        greenPart := (sampledColor >> 8) & 255
        bluePart := sampledColor & 255
        if (redPart >= 175 && redPart <= 255 && greenPart >= 100
            && greenPart <= 205 && bluePart <= 110
            && redPart > greenPart*1.18 && greenPart > bluePart*1.65)
            matches++
    }
    ; Four or more solid orange points is a distinctive panel signature.
    return matches >= 4
}

; RESULT DETECTOR v4.6: use OCR + visible green Return Home button signature.
; OCR of outlined Clash of Clans text can fail intermittently. Color probes are
; supporting evidence, not a general-purpose visual template detector.
IsGreenResultButton() {
    global GameHwnd
    if !GameOK()
        return false
    ; Three probes in known stable green interior of Return Home button,
    ; reference 1919x1079. Recheck at native game resolution if UI changes.
    for pt in [[870,970],[900,970],[1050,970]] {
        c := At(pt[1],pt[2])
        try rgb := PixelGetColor(c[1],c[2], "RGB")
        catch
            return false
        r := (rgb >> 16) & 255
        g := (rgb >> 8) & 255
        blue := rgb & 255
        if !(g >= 140 && g > r*1.3 && g > blue*1.5 && r >= 45 && blue < 140)
            return false
    }
    return true
}
IsResultScreen() {
    ; Green-button fallback reliably catches the user's 1920x1080 screenshot.
    ; If resolution / scaling / game art changes, fall back to multiple OCR ROIs.
    if IsGreenResultButton()
        return true
    buttonText := ReadText(750, 860, 440, 165)
    normalized := StrLower(RegExReplace(buttonText,"[^a-zA-Z]+",""))
    if InStr(normalized,"returnhome") || InStr(normalized,"backtovillage")
        return true
    title := StrLower(ReadText(540, 110, 570, 290))
    if RegExMatch(title,"i)(victory|total\s*damage)") {
        if RegExMatch(title,"i)(100\s*%|three\s*stars)")
            return true
    }
    return false
}

; ORDER MATTERS: RESULT then ARMY then PREVIEW/ACTIVE then MATCH then VILLAGE.
DetectState() {
    ; Prioritise unique, state-specific evidence. OCR may misread the heavily
    ; outlined CoC font; don't rely on exact 'Battle starts in' alone.
    if IsResultScreen()
        return "RESULT"
    armyTop := ReadText(270, 108, 760, 98)
    if RegExMatch(armyTop, "i)(my\s*army|saved\s*recipes|cookbook)")
        return "ARMY"
    ; Fast village recognition: test button before expensive OCR.
    if IsVillageVisual()
        return "VILLAGE"
    ; Check known UI geometry before reading stylized text. This fixes
    ; Multiplayer -> UNKNOWN loops where OCR sees only "Practice".
    if IsMatchVisual()
        return "MATCH"

    timer := ReadText(660, 0, 580, 125)
    lootHeader := ReadText(25, 45, 300, 90)
    rightLabel := ReadText(1550, 700, 355, 200)
    leftLabel := ReadText(0, 700, 270, 160)
    normalizedTimer := StrLower(RegExReplace(timer,"[^a-zA-Z0-9]+"," "))
    previewTimer := RegExMatch(normalizedTimer,"i)(starts|tarts|start|tart)[ ]*(in|in )")
    activeTimer := RegExMatch(normalizedTimer,"i)(ends|ehds|end)[ ]*(in|in )")
    hasNext := RegExMatch(rightLabel,"i)\bnext\b") || RegExMatch(rightLabel,"i)\b1700\b")
    hasEndBattle := RegExMatch(leftLabel,"i)end\s*battle")
    hasLoot := RegExMatch(lootHeader,"i)(available|availab|loot)")

    ; In preview the Next button is unique. Never call a battle ACTIVE
    ; while Next is visible, even if timer OCR is garbled.
    if hasNext && (hasEndBattle || hasLoot || previewTimer)
        return "PREVIEW"
    if previewTimer && (hasLoot || hasEndBattle)
        return "PREVIEW"
    if !hasNext && activeTimer && (hasLoot || hasEndBattle)
        return "ACTIVE"

    searching := ReadText(650, 400, 620, 220)
    if RegExMatch(searching,"i)(searching\s*(for)?\s*opponents)")
        return "SEARCHING"
    match := ReadText(70, 580, 380, 240)
    if RegExMatch(match,"i)(find\s*a\s*match|find\s*match)")
        return "MATCH"
    village := ReadText(0, 880, 220, 175)
    if RegExMatch(village,"i)\bbattle\b")
        return "VILLAGE"
    return "UNKNOWN"
}

CheckArmy() {
    global CkFull
    if !CkFull.Value
        return true
    ; From supplied My Army screenshot: capacity 342/352, spell 11/11.
    ; Require both sides equal. OCR failure => stop, not attack blindly.
    area := ReadText(800,260,330,85)
    if !RegExMatch(area,"(\d{2,3})\s*/\s*(\d{2,3})", &m) {
        SetBotStatus("Kapasitas pasukan tidak terbaca. Hentikan dan kalibrasi OCR")
        return false
    }
    if Integer(m[1]) != Integer(m[2]) {
        SetBotStatus("Pasukan belum penuh: " m[1] "/" m[2])
        return false
    }
    SetBotStatus("Kapasitas penuh: " m[1] "/" m[2])
    return true
}

StartBot(*) {
    global Running, Busy, DryRun, GameHwnd, EdGold, EdElixir, EdDark
    global GoldMin, ElixirMin, DarkMin, CkDry, BtnStart, BtnStop, Unknown
    if Running || Busy
        return
    if !GameHwnd || !WinExist("ahk_id " GameHwnd) {
        SetBotStatus("Pilih jendela game (F8) dahulu")
        return
    }
    ; Hide first: the floating window was contaminating the OCR screenshots.
    HideControlCenter()
    Sleep(180)
    if !WinActive("ahk_id " GameHwnd) {
        try WinActivate("ahk_id " GameHwnd)
        try WinWaitActive("ahk_id " GameHwnd,, 2)
        if !WinActive("ahk_id " GameHwnd) {
            ShowControlCenter()
            SetBotStatus("Gagal mengaktifkan game. Klik jendela game, lalu tekan F1")
            return
        }
    }
    try {
        GoldMin := Integer(EdGold.Value)
        ElixirMin := Integer(EdElixir.Value)
        DarkMin := Integer(EdDark.Value)
        if GoldMin < 0 || ElixirMin < 0 || DarkMin < 0
            throw Error("negatif")
    } catch {
        ShowControlCenter()
        SetBotStatus("Minimum loot harus angka nonnegatif")
        return
    }
    DryRun := CkDry.Value = 1
    Unknown := 0
    Running := true
    BtnStart.Enabled := false
    BtnStop.Enabled := true
    SetBotStatus(DryRun ? "DRY RUN: tidak mengirim input ke game" : "Berjalan")
    SetTimer(BotLoop,-10)
}
StopBot(*) {
    global Running, BtnStart, BtnStop
    Running := false
    BtnStart.Enabled := true
    BtnStop.Enabled := false
    ShowControlCenter()
    SetBotStatus("Berhenti")
}

Deploy() {
    global Profile, Attacks, TxtCounter
    if !ValidatePlan(false) {
        SetBotStatus("Profil kosong / jumlah pasukan melebihi stok. Buka Editor, periksa profil aktif dan langkah.")
        return false
    }
    for index, step in Profile {
        if !GameOK()
            return false
        key := step["key"]
        mode := step.Has("mode") ? step["mode"] : "deploy"
        SetBotStatus("Langkah " index "/" Profile.Length ": " key " [" mode "]")
        if mode = "ability" {
            ; Tekan key hero lagi untuk mengaktifkan kemampuan, TANPA klik peta.
            if !GameKey(key) || !Wait(step["delay"])
                return false
            continue
        }
        if !GameKey(key)
            return false
        Loop step["count"] {
            if !GameClick(step["x"], step["y"]) || !Wait(step["delay"])
                return false
        }
    }
    Attacks++
    TxtCounter.Text := "Serangan: " Attacks " (urutan dijalankan)"
    SetBotStatus("Menunggu hasil; tidak deploy lagi saat ACTIVE")
    return true
}
WaitForResult() {
    ; Never assume a deployed sequence is proof of a completed battle.
    ; Observe Victory and verify the transition back to Village.
    t0 := A_TickCount
    lastDiag := t0
    while GameOK() && A_TickCount-t0 < 210000 {
        if IsResultScreen() {
            Log("RESULT DETECTED OCR / GREEN BUTTON")
            SetBotStatus("Hasil terdeteksi: Return Home")
            if !GameClick(955,940)
                return false
            ; Wait for village rather than accepting an arbitrary transient screen.
            confirmStart := A_TickCount
            villageHits := 0
            while GameOK() && A_TickCount-confirmStart < 35000 {
                ; Visual fallback sangat penting bila OCR teks Battle gagal.
                state := DetectState()
                if state = "VILLAGE" || IsVillageVisual() {
                    villageHits++
                    if villageHits >= 2 {
                        Log("RESULT -> VILLAGE confirmed (2 checks)")
                        return true
                    }
                } else
                    villageHits := 0
                if !Wait(650)
                    return false
            }
            ; Jangan klik tombol lain jika state belum terverifikasi.
            ; Kembalikan kontrol ke loop pemulihan yang hanya mengamati layar.
            Log("RESULT RETURN HOME: belum terkonfirmasi; masuk pemulihan pasif")
            SetBotStatus("Return Home belum dikonfirmasi; pemulihan pasif")
            return "RECOVER"
        }
        if A_TickCount-lastDiag > 10000 {
            Log("RESULT WAIT: green=" IsGreenResultButton() " timer=" CleanDiagnostic(ReadText(680,0,500,120)))
            lastDiag := A_TickCount
        }
        if !Wait(800)
            return false
    }
    SetBotStatus("Timeout menunggu hasil; periksa RESULT WAIT di log")
    return false
}
BotLoop() {
    global Busy, Running, Unknown, MaxUnknown, DryRun, BtnStart, BtnStop
    if Busy || !Running
        return
    Busy := true
    try {
        MainCycle:
        while Running {
            if !GameOK() {
                SetBotStatus("Jendela tidak aktif; dihentikan")
                break
            }
            state := DetectState()
            if state != "UNKNOWN" || Unknown = 0 || Mod(Unknown, 10) = 0
                Log("STATE " state)
            if state = "UNKNOWN" {
                Unknown++
                if Unknown = 3 || Unknown = 10 {
                    Log("UNKNOWN CHECK " Unknown " timer=" CleanDiagnostic(ReadText(690,0,535,125)) " right=" CleanDiagnostic(ReadText(1520,690,390,215)))
                }
                if Unknown >= MaxUnknown {
                    ; Tidak menghentikan bot hanya karena OCR gagal. Tetap pasif:
                    ; tidak boleh klik sebelum salah satu state terbukti.
                    if Unknown = MaxUnknown || Mod(Unknown, 30) = 0 {
                        Log("RECOVERY PASSIVE: UNKNOWN " Unknown " kali; tidak klik, lanjut deteksi")
                        SetBotStatus("Mencari ulang tampilan game (UNKNOWN " Unknown "); F2 untuk stop")
                    }
                    if !Wait(1800)
                        break
                } else if !Wait(850)
                    break
                continue
            }
            Unknown := 0
            if DryRun {
                SetBotStatus("DRY RUN mendeteksi: " state " (stop untuk langkah berikutnya)")
                break
            }
            switch state {
                case "VILLAGE":
                    SetBotStatus("Desa -> Battle")
                    if !GameClick(103,975) || !Wait(1100)
                        break MainCycle
                case "MATCH":
                    Log("MATCH CONFIRMED: visual=" IsMatchVisual())
                    SetBotStatus("Multiplayer -> Find a Match")
                    if !GameClick(270,755) || !Wait(1100)
                        break MainCycle
                case "ARMY":
                    if !CheckArmy()
                        break MainCycle
                    SetBotStatus("My Army -> Attack")
                    if !GameClick(1625,925) || !Wait(1700)
                        break MainCycle
                case "SEARCHING":
                    SetBotStatus("Menunggu lawan")
                    if !Wait(1300)
                        break MainCycle
                case "PREVIEW":
                    loot := CheckLoot()
                    if loot = "INVALID" {
                        ; OCR tidak terbaca bukan alasan menghentikan seluruh sesi.
                        ; Hindari menyerang jika angka tidak pasti; bila PREVIEW
                        ; terverifikasi, Next diperbolehkan setelah retry terbatas.
                        Log("LOOT INVALID: baca ulang, tidak berhenti")
                        if !Wait(600)
                            break MainCycle
                        loot := CheckLoot()
                        if loot = "INVALID" {
                            if DetectState() = "PREVIEW" {
                                Log("LOOT INVALID 2x: PREVIEW terverifikasi, Next")
                                SetBotStatus("Loot tidak terbaca 2x; melewati lawan")
                                if !GameClick(1770,820) || !Wait(1400)
                                    break MainCycle
                                continue MainCycle
                            }
                            SetBotStatus("OCR belum pasti; menunggu state valid")
                            continue MainCycle
                        }
                    }
                    if loot = "SKIP" {
                        SetBotStatus("Loot tidak sesuai -> Next")
                        if !GameClick(1770,820) || !Wait(1400)
                            break MainCycle
                    } else {
                        SetBotStatus("Loot sesuai -> jalankan profil")
                        if !Deploy()
                            break MainCycle
                        resultWait := WaitForResult()
                        if resultWait = false
                            break MainCycle
                    }
                case "ACTIVE":
                    SetBotStatus("Serangan sedang berlangsung, tunggu hasil")
                    resultWait := WaitForResult()
                    if resultWait = false
                        break MainCycle
                case "RESULT":
                    SetBotStatus("Return Home")
                    if !GameClick(955,940)
                        break MainCycle
                    confirmed := false
                    villageHits := 0
                    Loop 45 {
                        if !Wait(700)
                            break
                        if DetectState() = "VILLAGE" || IsVillageVisual() {
                            villageHits++
                            if villageHits >= 2 {
                                confirmed := true
                                Log("RESULT -> VILLAGE confirmed (2 checks)")
                                break
                            }
                        } else
                            villageHits := 0
                    }
                    if !confirmed {
                        SetBotStatus("Return Home belum terkonfirmasi; memeriksa ulang")
                        Log("RESULT -> RECOVERY: belum konfirmasi desa")
                    }
            }
            if !Wait(400)
                break
        }
    } catch as e {
        SetBotStatus("ERROR " e.Message " (line " e.Line ")")
        Log("FATAL " e.Message " line " e.Line)
    } finally {
        Busy := false
        Running := false
        BtnStart.Enabled := true
        BtnStop.Enabled := false
        ShowControlCenter()
    }
}

; ---------------- Editor multi titik, profil & hero (AHK v2) ----------------
IsHero(key) {
    return InStr("|q|w|e|r|", "|" key "|") > 0
}
CurrentKey() {
    global KeyChoice
    return SubStr(KeyChoice.Text,1,1)
}
KeyIndex(key) {
    global KeyOrder
    for i,k in KeyOrder
        if k = key
            return i
    return 1
}
UsedCount(key, skipIndex := 0) {
    global Profile
    sum := 0
    for i,step in Profile {
        if i != skipIndex && step["key"] = key && (!step.Has("mode") || step["mode"] = "deploy")
            sum += step["count"]
    }
    return sum
}
ValidatePlan(showError := true) {
    global Profile, KeyLimits, KeyOrder
    if Profile.Length = 0 {
        if showError
            MsgBox("Profil masih kosong. Tambahkan titik pasukan terlebih dahulu.", "COC Studio")
        return false
    }
    for key in KeyOrder {
        used := UsedCount(key)
        if used > KeyLimits[key] || (IsHero(key) && used > 1) {
            if showError
                MsgBox("Tombol " key ": " used " unit direncanakan, tetapi hanya " KeyLimits[key] " tersedia. Ubah jumlah/titik terlebih dahulu.", "Kelebihan unit")
            return false
        }
    }
    placed := Map("q",false,"w",false,"e",false,"r",false)
    activated := Map("q",false,"w",false,"e",false,"r",false)
    for idx,step in Profile {
        mode := step.Has("mode") ? step["mode"] : "deploy"
        key := step["key"]
        if mode = "ability" {
            if !IsHero(key) || !placed[key] || activated[key] {
                if showError
                    MsgBox("Langkah " idx ": kemampuan hero " key " harus SETELAH penempatan hero dan maksimal satu kali.", "Urutan hero keliru")
                return false
            }
            activated[key] := true
        } else if IsHero(key)
            placed[key] := true
    }
    return true
}

OpenEditor(*) {
    global EditorGui, Pic, StepList, KeyChoice, CountInput, DelayInput, PointInfo
    global Running, MarkerControls, LimitInput, LimitSummary, ProfileLabel
    global KeyDescriptions, CurrentEditorKey, MovePointNext, RefW, RefH
    if Running {
        SetBotStatus("Hentikan proses terlebih dahulu sebelum mengubah profil")
        return
    }
    if IsObject(EditorGui) {
        try {
            EditorGui.Show()
            return
        }
    }
    if !FileExist(A_ScriptDir "\preview_attack.png") {
        MsgBox("Gambar preview_attack.png tidak ditemukan di folder script.", "File gambar hilang", "Icon!")
        return
    }
    MarkerControls := []
    MovePointNext := false
    ; Jangan melampaui work area ketika Windows memakai skala 125% / 150%.
    MonitorGetWorkArea(1, &left, &top, &right, &bottom)
    workW := right-left, workH := bottom-top
    editorW := Min(980, Max(620,workW-70))
    editorH := Min(765, Max(540,workH-85))
    picH := Max(205, Min(470, editorH-330))
    picW := Round(picH*RefW/RefH)
    if picW > editorW-28 {
        picW := editorW-28
        picH := Round(picW*RefH/RefW)
    }
    EditorGui := Gui("-DPIScale +AlwaysOnTop", "COC Studio v4.8 | Attack Planner")
    EditorGui.BackColor := "F2F5FA"
    EditorGui.SetFont("s9 c24364B", "Segoe UI")
    EditorGui.AddText("x12 y9 w" (editorW-180), "ATTACK PLANNER   |   Pilih unit, tentukan jumlah, kemudian klik peta. Esc = tutup.")
    EditorGui.AddButton("x" (editorW-145) " y5 w132 h29", "TUTUP EDITOR").OnEvent("Click", HideEditor)
    Pic := EditorGui.AddPicture("x12 y38 w" picW " h" picH, A_ScriptDir "\preview_attack.png")
    Pic.OnEvent("Click", PictureClick)
    if editorW-picW >= 180 {
        rightX := picW+25
        EditorGui.AddText("x" rightX " y50 w" (editorW-rightX-12) " h140", "PETUNJUK:`n`n- 1 / 2 = pasukan`n- Q/W/E/R = hero`n- A/S/D = spell`n- Klik gambar untuk titik baru`n- Dobel klik tabel untuk edit`n- Klik 'Kemampuan' untuk skill hero")
        EditorGui.AddText("x" rightX " y206 w" (editorW-rightX-12) " h112", "PENTING:`nTitik ini statis sesuai peta referensi. Tidak otomatis memeriksa batas deploy legal pada base lain.")
    }
    cy := 38 + picH + 12
    EditorGui.AddText("x12 y" (cy+4) " w42", "Tombol")
    KeyChoice := EditorGui.AddDropDownList("x58 y" cy " w173 Choose1", KeyDescriptions)
    EditorGui.AddText("x244 y" (cy+4) " w48", "Dibawa")
    LimitInput := EditorGui.AddEdit("x295 y" cy " w56 Number", "25")
    EditorGui.AddText("x364 y" (cy+4) " w62", "Di titik")
    CountInput := EditorGui.AddEdit("x426 y" cy " w54 Number", "1")
    EditorGui.AddText("x491 y" (cy+4) " w61", "Jeda ms")
    DelayInput := EditorGui.AddEdit("x549 y" cy " w66 Number", "150")
    LimitSummary := EditorGui.AddText("x627 y" (cy+4) " w" Max(5,editorW-641), "0/25")
    KeyChoice.OnEvent("Change", OnKeyChange)
    LimitInput.OnEvent("Change", OnLimitChanged)
    cy2 := cy+38
    EditorGui.AddButton("x12 y" cy2 " w120 h30", "Ubah baris").OnEvent("Click", EditSelectedStep)
    EditorGui.AddButton("x139 y" cy2 " w133 h30", "Pindah titik").OnEvent("Click", PrepareMovePoint)
    EditorGui.AddButton("x279 y" cy2 " w147 h30", "Kemampuan hero").OnEvent("Click", AddHeroAbility)
    EditorGui.AddButton("x433 y" cy2 " w100 h30", "Hapus baris").OnEvent("Click", RemoveStep)
    PointInfo := EditorGui.AddText("x543 y" (cy2+5) " w" Max(25, editorW-556), "Pilih unit, lalu klik gambar")
    listY := cy2+41
    listW := editorW-219
    listH := Max(105,editorH-listY-48)
    StepList := EditorGui.AddListView("x12 y" listY " w" listW " h" listH " Grid", ["#","Aksi","Key","X","Y","Jumlah","Jeda"])
    StepList.SetFont("s9 c202F48", "Segoe UI")
    for idx,width in [35,90,48,72,72,80,80]
        StepList.ModifyCol(idx,width)
    StepList.OnEvent("DoubleClick", SelectedStepToForm)
    bx := editorW-197
    EditorGui.AddButton("x" bx " y" listY " w90 h29", "Naik").OnEvent("Click", (*) => MoveStep(-1))
    EditorGui.AddButton("x" (bx+97) " y" listY " w90 h29", "Turun").OnEvent("Click", (*) => MoveStep(1))
    EditorGui.AddButton("x" bx " y" (listY+37) " w187 h29", "Simpan profil").OnEvent("Click", SaveProfile)
    EditorGui.AddButton("x" bx " y" (listY+73) " w187 h29", "Simpan sebagai ...").OnEvent("Click", SaveAsProfile)
    EditorGui.AddButton("x" bx " y" (listY+109) " w187 h29", "Buka profil lain...").OnEvent("Click", LoadAnotherProfile)
    footerY := editorH-37
    ProfileLabel := EditorGui.AddText("x12 y" (footerY+7) " w" (editorW-165), "Profil: ")
    EditorGui.AddButton("x" (editorW-145) " y" footerY " w132 h29", "Kembali ke GUI").OnEvent("Click", HideEditor)
    EditorGui.OnEvent("Close", HideEditor)
    EditorGui.OnEvent("Escape", HideEditor)
    EditorGui.Show("w" editorW " h" editorH " Center")
    CurrentEditorKey := "1"
    OnKeyChange()
    RefreshSteps()
}

HideEditor(*) {
    global EditorGui, MovePointNext, MainGui
    MovePointNext := false
    if IsObject(EditorGui)
        EditorGui.Hide()
    MainGui.Show()
}

OnKeyChange(*) {
    global CurrentEditorKey, KeyLimits, LimitInput, CountInput
    ; Ketika mengganti unit, kolom 'Dibawa' membaca kuota milik tombol tersebut.
    CurrentEditorKey := CurrentKey()
    LimitInput.Value := KeyLimits[CurrentEditorKey]
    if IsHero(CurrentEditorKey)
        CountInput.Value := 1
    UpdateLimitSummary()
}
OnLimitChanged(*) {
    global KeyLimits, CurrentEditorKey, LimitInput
    value := Trim(LimitInput.Value)
    if value = "" || !RegExMatch(value, "^\d+$")
        return
    unitCount := Integer(value)
    if unitCount < 0 || unitCount > 500
        return
    if IsHero(CurrentEditorKey) && unitCount > 1
        return
    KeyLimits[CurrentEditorKey] := unitCount
    UpdateLimitSummary()
}
UpdateLimitSummary() {
    global LimitSummary, KeyLimits, CurrentEditorKey
    if !IsObject(LimitSummary)
        return
    used := UsedCount(CurrentEditorKey)
    LimitSummary.Text := "Dipakai " used "/" KeyLimits[CurrentEditorKey]
}

ValidateEditorInput(&key, &cnt, &delay, &message) {
    global CountInput, DelayInput
    key := CurrentKey()
    rawCnt := Trim(CountInput.Value)
    rawDelay := Trim(DelayInput.Value)
    if !RegExMatch(rawCnt, "^\d+$") || !RegExMatch(rawDelay, "^\d+$") {
        message := "Isi jumlah dan jeda menggunakan angka bulat."
        return false
    }
    cnt := Integer(rawCnt), delay := Integer(rawDelay)
    if cnt < 1 || cnt > 200 || delay < 50 || delay > 5000 {
        message := "Jumlah 1-200 per titik, jeda 50-5000 ms."
        return false
    }
    if IsHero(key) && cnt != 1 {
        message := "Hero hanya dapat ditempatkan 1 kali per langkah. Isi 'Di titik' = 1."
        return false
    }
    message := ""
    return true
}

PictureClick(*) {
    global Pic, EditorGui, RefW, RefH, Profile, PointInfo, MovePointNext
    global StepList, KeyLimits
    MouseGetPos(&mx,&my)
    WinGetClientPos(&wx,&wy,,, "ahk_id " EditorGui.Hwnd)
    Pic.GetPos(&px,&py,&pw,&ph)
    relx := mx-wx-px, rely := my-wy-py
    if relx < 0 || rely < 0 || relx >= pw || rely >= ph || pw <= 0 || ph <= 0
        return
    x := Round(relx*RefW/pw), y := Round(rely*RefH/ph)
    ; Batas dasar HUD. Bukan deteksi deployment legal yang dinamis.
    if y < 100 || y >= 910 || x < 95 || x > RefW-95 {
        MsgBox("Titik berada di area HUD / tepi layar. Pilih titik di tepi peta yang legal.", "Titik kurang tepat")
        return
    }
    if MovePointNext {
        index := StepList.GetNext()
        if index >= 1 && index <= Profile.Length {
            if Profile[index]["mode"] = "ability" {
                MsgBox("Kemampuan hero tidak memakai koordinat. Pilih baris deploy.")
                MovePointNext := false
                return
            }
            Profile[index]["x"] := x, Profile[index]["y"] := y
            PointInfo.Text := "Baris " index " dipindah: " x "," y
            MovePointNext := false
            RefreshSteps(index)
        }
        return
    }
    key := "", cnt := 0, delay := 0, msg := ""
    if !ValidateEditorInput(&key, &cnt, &delay, &msg) {
        MsgBox(msg, "Input tidak valid")
        return
    }
    if UsedCount(key)+cnt > KeyLimits[key] {
        MsgBox("Total " key " akan menjadi " UsedCount(key)+cnt ", sedangkan 'Dibawa' hanya " KeyLimits[key] ". Tambah kuota atau kurangi jumlah per titik.", "Jumlah melebihi kapasitas")
        return
    }
    Profile.Push(Map("mode","deploy", "key",key, "x",x, "y",y, "count",cnt, "delay",delay))
    PointInfo.Text := "Ditambah: " key " x" cnt " pada " x "," y
    RefreshSteps(Profile.Length)
}

AddHeroAbility(*) {
    global Profile, DelayInput, PointInfo
    key := CurrentKey()
    if !IsHero(key) {
        MsgBox("Pilih Q/W/E/R untuk mengaktifkan skill hero. Skill tidak memakai titik peta.", "Kemampuan hero")
        return
    }
    if UsedCount(key) = 0 {
        MsgBox("Letakkan hero " key " pada peta terlebih dahulu, baru tambahkan langkah kemampuan.", "Hero belum ditempatkan")
        return
    }
    for step in Profile
        if (step["key"] = key && step["mode"] = "ability") {
            MsgBox("Langkah kemampuan untuk hero " key " sudah ada.", "Langkah duplikat")
            return
        }
    delay := 350
    try delay := Integer(DelayInput.Value)
    delay := Max(50,Min(5000,delay))
    Profile.Push(Map("mode","ability", "key",key,"x",0,"y",0,"count",1,"delay",delay))
    PointInfo.Text := "Kemampuan hero " key " ditambahkan (tekan sekali)"
    RefreshSteps(Profile.Length)
}

SelectedStepToForm(*) {
    global StepList, Profile, KeyChoice, CountInput, DelayInput, LimitInput
    index := StepList.GetNext()
    if index < 1 || index > Profile.Length
        return
    step := Profile[index]
    KeyChoice.Choose(KeyIndex(step["key"]))
    OnKeyChange()
    CountInput.Value := step["count"]
    DelayInput.Value := step["delay"]
}
EditSelectedStep(*) {
    global StepList, Profile, KeyLimits, PointInfo
    index := StepList.GetNext()
    if index < 1 {
        MsgBox("Pilih satu baris di tabel terlebih dahulu (atau dobel klik baris).", "Ubah langkah")
        return
    }
    key := "", cnt := 0, delay := 0, msg := ""
    if !ValidateEditorInput(&key, &cnt, &delay, &msg) {
        MsgBox(msg)
        return
    }
    old := Profile[index]
    if old["mode"] = "ability" {
        if !IsHero(key) {
            MsgBox("Langkah kemampuan harus menggunakan key hero Q/W/E/R.")
            return
        }
        cnt := 1
    } else if UsedCount(key,index)+cnt > KeyLimits[key] {
        MsgBox("Melebihi jumlah yang dibawa untuk tombol " key ".")
        return
    }
    old["key"] := key, old["count"] := cnt, old["delay"] := delay
    PointInfo.Text := "Langkah " index " berhasil diubah"
    RefreshSteps(index)
}
PrepareMovePoint(*) {
    global MovePointNext, StepList, PointInfo, Profile
    index := StepList.GetNext()
    if index < 1 {
        MsgBox("Pilih baris deploy yang ingin dipindahkan terlebih dahulu.")
        return
    }
    if Profile[index]["mode"] = "ability" {
        MsgBox("Baris skill hero tidak memiliki koordinat.")
        return
    }
    MovePointNext := true
    PointInfo.Text := "Klik TITIK BARU untuk baris " index
}
RefreshSteps(selected := 0) {
    global Profile, StepList, MarkerControls, EditorGui, Pic, RefW, RefH, ProfileLabel, CurrentProfile
    if !IsObject(StepList)
        return
    StepList.Delete()
    for control in MarkerControls
        try control.Visible := false
    MarkerControls := []
    Pic.GetPos(&px,&py,&pw,&ph)
    for idx,item in Profile {
        mode := item.Has("mode") ? item["mode"] : "deploy"
        StepList.Add("",idx, mode = "ability" ? "SKILL" : "DEPLOY", item["key"],
            mode = "ability" ? "-" : item["x"], mode = "ability" ? "-" : item["y"],
            mode = "ability" ? "-" : item["count"],item["delay"])
        if mode = "ability"
            continue
        sx := px+Round(item["x"]*pw/RefW)-10
        sy := py+Round(item["y"]*ph/RefH)-10
        marker := EditorGui.AddText("x" sx " y" sy " w22 h22 Center cFFFFFF BackgroundC02020 Disabled",idx)
        MarkerControls.Push(marker)
    }
    if selected > 0 && selected <= Profile.Length
        StepList.Modify(selected,"Select Focus Vis")
    if IsObject(ProfileLabel)
        ProfileLabel.Text := "Profil aktif: " CurrentProfile " | " Profile.Length " langkah"
    UpdateLimitSummary()
}
MoveStep(direction) {
    global Profile, StepList
    index := StepList.GetNext()
    newIndex := index+direction
    if index < 1 || newIndex < 1 || newIndex > Profile.Length
        return
    temp := Profile[index], Profile[index] := Profile[newIndex], Profile[newIndex] := temp
    RefreshSteps(newIndex)
}
RemoveStep(*) {
    global Profile, StepList
    index := StepList.GetNext()
    if index < 1
        return
    Profile.RemoveAt(index)
    RefreshSteps()
}

SaveProfile(*) {
    global ProfilePath, Profile, KeyLimits, KeyOrder, CurrentProfile, ProfilesDir
    if !ValidatePlan()
        return
    try {
        DirCreate(ProfilesDir)
        tempPath := ProfilePath ".tmp"
        if FileExist(tempPath)
            FileDelete(tempPath)
        IniWrite(4, tempPath,"Profile","Version")
        IniWrite(Profile.Length,tempPath,"Profile","Steps")
        for index,item in Profile {
            line := item["key"] "|" item["x"] "|" item["y"] "|" item["count"] "|" item["delay"] "|" item["mode"]
            IniWrite(line, tempPath,"Profile","Step" index)
        }
        for key in KeyOrder
            IniWrite(KeyLimits[key],tempPath,"Limits",key)
        FileMove(tempPath,ProfilePath,1)
        SetBotStatus("Profil tersimpan: " ProfilePath)
        MsgBox("Profil '" CurrentProfile "' berhasil disimpan.`n" ProfilePath,"Berhasil")
    } catch as fileFailure {
        MsgBox("Gagal menyimpan profil: " fileFailure.Message,"Error")
    }
}
SaveAsProfile(*) {
    global ProfilePath, CurrentProfile, ProfilesDir
    result := InputBox("Masukkan nama strategi, misalnya Farming, Dark Elixir, atau Trophy:", "Simpan Profil Baru", "w410 h140",CurrentProfile)
    if result.Result != "OK"
        return
    name := Trim(result.Value)
    if !RegExMatch(name,"^[\p{L}\p{N}_ -]{1,50}$") {
        MsgBox("Nama hanya boleh berisi huruf, angka, spasi, '-' dan '_', maksimal 50 karakter.")
        return
    }
    newPath := ProfilesDir "\" name ".ini"
    if FileExist(newPath) && MsgBox("Profil sudah ada. Timpa?", "Konfirmasi","YesNo Icon!") != "Yes"
        return
    if !ValidatePlan()
        return
    ProfilePath := newPath, CurrentProfile := name
    SaveProfile()
    RefreshSteps()
}
LoadAnotherProfile(*) {
    global ProfilesDir
    path := FileSelect(1, ProfilesDir,"Pilih profil INI", "Profil (*.ini)")
    if path = ""
        return
    if LoadProfile(path) {
        RefreshSteps()
        SetBotStatus("Profil dibuka: " path)
    } else
        MsgBox("Profil gagal dibaca. Periksa format file / log.", "Error")
}
LoadProfile(path := "") {
    global Profile, ProfilePath, ProfilesDir, KeyLimits, KeyOrder, CurrentProfile, RefW, RefH
    if path = "" {
        if FileExist(ProfilePath)
            path := ProfilePath
        else if FileExist(A_ScriptDir "\attack_profile.ini")
            path := A_ScriptDir "\attack_profile.ini" ; migrasi profil v3, tanpa menghapus sumber
        else
            return true
    }
    if !FileExist(path)
        return false
    try {
        count := Integer(IniRead(path,"Profile","Steps",0))
        if count < 0 || count > 150
            throw Error("Langkah di luar rentang")
        loadedSteps := []
        Loop count {
            parts := StrSplit(IniRead(path,"Profile","Step" A_Index,""),"|")
            if parts.Length != 5 && parts.Length != 6
                throw Error("Format Step" A_Index " salah")
            key := StrLower(parts[1]), x := Integer(parts[2]), y := Integer(parts[3])
            howMany := Integer(parts[4]), delayMs := Integer(parts[5])
            mode := parts.Length = 6 ? parts[6] : "deploy"
            if !RegExMatch(key,"^(1|2|3|4|5|q|w|e|r|a|s|d)$")
                || !InStr("|deploy|ability|","|" mode "|")
                || x < 0 || y < 0 || x >= RefW || y >= RefH
                || howMany < 1 || howMany > 200 || delayMs < 50 || delayMs > 5000
                throw Error("Nilai Step" A_Index " tidak valid")
            loadedSteps.Push(Map("key",key,"x",x,"y",y,"count",howMany,"delay",delayMs,"mode",mode))
        }
        limits := KeyLimits.Clone()
        for key in KeyOrder {
            value := Integer(IniRead(path,"Limits",key,limits[key]))
            if value < 0 || value > 500 || (IsHero(key) && value > 1)
                throw Error("Batas " key " tidak valid")
            limits[key] := value
        }
        ; Jangan menaikkan kuota hanya karena profil lama memakai terlalu banyak unit.
        ; Langkah lama tetap dapat dibuka; validasi akan meminta pengguna membetulkannya.
        Profile := loadedSteps, KeyLimits := limits
        SplitPath(path,&name,&dir,&ext,&nameNoExt)
        if (path = A_ScriptDir "\attack_profile.ini") {
            ProfilePath := ProfilesDir "\Migrasi_v3.ini"
            CurrentProfile := "Migrasi_v3"
        } else {
            ProfilePath := path
            CurrentProfile := nameNoExt
        }
        return true
    } catch as fileFailure {
        Log("LOAD PROFILE ERROR " fileFailure.Message)
        return false
    }
}
