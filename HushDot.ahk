; <COMPILER: v1.1.37.02a2>
#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-SetName HushDot
;@Ahk2Exe-SetDescription HushDot - Privacy Signals: see which app uses your mic or camera
;@Ahk2Exe-SetVersion 2.3.0
;@Ahk2Exe-SetCopyright Copyright (c) 2026 Raja Mukherjee (MuteGuard). HushDot (formerly TrayMute) fork - MIT License.
;@Ahk2Exe-SetMainIcon icons\app.ico
#UseHook true
Persistent
#Include %A_ScriptDir%\lib\I18n.ahk
#Include %A_ScriptDir%\lib\GoogleTranslate.ahk
#Include %A_ScriptDir%\lib\LanguageDialog.ahk
#Include %A_ScriptDir%\lib\BluetoothAudio.ahk
class MicController {
static AvailableMics    := Map()
static CurrentMicName   := ""
static CurrentMicId     := ""
static IsMuted          := false
static LastMicMuteState := -1
; Apps currently using a microphone (shown as an orange dot on the mic icon, names in the tooltip).
static MicUsers             := []
; Speaker picked in the UI, applied to Windows after a short pause (see ApplySpeakerChoice).
static PendingSpeakerChoice := ""
static SpeakerChoiceTimer   := ""
; Same for the microphone (see ApplyMicChoice).
static PendingMicChoice     := ""
static MicChoiceTimer       := ""
static AvailableSpeakers    := Map()
static CurrentSpeakerName   := ""
static CurrentSpeakerId     := ""
static IsSpeakerMuted       := false
static LastSpeakerMuteState := -1
static IconPathUnmuted := A_ScriptDir "\icons\light\unmute.ico"
static IconIdxUnmuted  := 0
static IconPathMuted   := A_ScriptDir "\icons\light\mute.ico"
static IconIdxMuted    := 0
static SpkIconPathOn   := A_ScriptDir "\icons\light\spk_on.ico"
static SpkIconIdxOn    := 0
static SpkIconPathOff  := A_ScriptDir "\icons\light\spk_off.ico"
static SpkIconIdxOff   := 0
static MicShortcutKey       := "#!m"
static SpkShortcutKey       := "#!s"
static EnableMiniWindow     := false
static DarkMode             := false
static RunOnStart           := false
static MuteAllMics          := true
static MuteAllSpeakers      := true
; "Mute all" runtime state per device group. Flow: 1 = microphones, 0 = speakers.
; Section is the .ini section that stores it ([MuteAll] kept for existing mic state).
static MicAll := {Flow: 1, Section: "MuteAll",    Active: false, RestoreIds: [], PendingIds: [], KnownIds: Map()}
static SpkAll := {Flow: 0, Section: "MuteAllSpk", Active: false, RestoreIds: [], PendingIds: [], KnownIds: Map()}
; Speakers follow the selected output while "mute all" is not engaged: its icon shows that
; output, and if it was muted elsewhere (e.g. keyboard mute key) a click unmutes it. Mics
; keep "any mic live = active" for privacy.
static SpkFollowsSelected := true
static MiniWindowSize       := 120
static MiniWindowBorder     := false
static ShowMiniMicIcon      := true
static ShowMiniSpkIcon      := true
static MainGui       := ""
static MiniGui       := ""
static SettingsGui   := ""
static TextMicStatus := ""
static TextSpkStatus := ""
static BtnHushDot  := ""
static BtnSpkToggle  := ""
static DropdownMics  := ""
static DropdownSpks  := ""
static MiniMicIconCtrl := ""
static MiniSpkIconCtrl := ""
static MiniMenu := ""
static MiniWindowCenterX := ""
static MiniWindowCenterY := ""
static MiniWindowSavedX := ""
static MiniWindowSavedY := ""
static MiniHitTestHandler := ""
static MiniCursorHandler := ""
static MiniMoveHandler := ""
static SpeakerLastToggleTime := 0
; Our own tray icons (ExtraTrayIcon); the microphone icon is AutoHotkey's own tray icon.
static SpkTray       := ""
static CamTray       := ""
static RecreateTrayTimer := ""
; Which icons are shown in the system tray (at least one stays visible).
static ShowTrayMic   := true
static ShowTraySpk   := true
static ShowTrayCam   := true
; "HushDot is running" box when started by hand (can be turned off).
static ShowStartupBox := true
; Interface language code ("en" = built-in English, otherwise lang\<code>.ini).
static Language := "en"
; Camera indicator: apps using a camera, and whether the Windows Camera app is open.
static CamUsers      := []
static CamAppOpen    := false
; Camera helper (HushDot.Sensors.exe): live camera users from the Windows sensor activity API.
static SensorHelperPid      := 0
static SensorHelperRestarts := 0
static CamHelperActive      := false
static CamHelperUsers       := []
static IconTheme     := "light"
static SettingsDdMic        := ""
static SettingsDdSpk        := ""
static SettingsLblMicStatus := ""
static SettingsLblSpkStatus := ""
static SettingsLblMicPick    := ""
; Settings page shown, and the function that closes the window (used when the language changes).
static SettingsPage         := 1
static CloseSettingsFn      := ""
static DeviceCheckCounter   := 0
static PendingRefreshTimer  := ""
static IniPath  := ""
static AppName  := "HushDot"
; Shown in the tray menu, Settings and About. Keep ;@Ahk2Exe-SetVersion at the top in sync.
static Version  := "2.3"
static SettingsSavedLbl := ""
static ThemeBg      := ""
static ThemeCard    := ""
static ThemeFg      := ""
static ThemeSub     := ""
static ThemeAccent  := ""
static ThemeBorder  := ""
static ThemeHover   := ""
__New() {
throw Error("Static class")
}
static ApplyTheme() {
if this.DarkMode {
this.ThemeBg     := "202020"
this.ThemeCard   := "2D2D2D"
this.ThemeFg     := "FFFFFF"
this.ThemeSub    := "9E9E9E"
this.ThemeAccent := "60CDFF"
this.ThemeBorder := "3D3D3D"
this.ThemeHover  := "383838"
} else {
this.ThemeBg     := "F3F3F3"
this.ThemeCard   := "FFFFFF"
this.ThemeFg     := "1A1A1A"
this.ThemeSub    := "616161"
this.ThemeAccent := "0078D4"
this.ThemeBorder := "E0E0E0"
this.ThemeHover  := "E8E8E8"
}
iconTheme := this.TaskbarUsesLightTheme() ? "light" : "dark"
this.IconTheme := iconTheme
otherTheme := (iconTheme = "light") ? "dark" : "light"
this.IconPathUnmuted := StrReplace(this.IconPathUnmuted, "\icons\" otherTheme "\", "\icons\" iconTheme "\")
this.IconPathMuted   := StrReplace(this.IconPathMuted,   "\icons\" otherTheme "\", "\icons\" iconTheme "\")
this.SpkIconPathOn   := StrReplace(this.SpkIconPathOn,   "\icons\" otherTheme "\", "\icons\" iconTheme "\")
this.SpkIconPathOff  := StrReplace(this.SpkIconPathOff,  "\icons\" otherTheme "\", "\icons\" iconTheme "\")
this.IconPathUnmuted := StrReplace(this.IconPathUnmuted, "\icons\unmute.ico", "\icons\" iconTheme "\unmute.ico")
this.IconPathMuted   := StrReplace(this.IconPathMuted,   "\icons\mute.ico",   "\icons\" iconTheme "\mute.ico")
this.SpkIconPathOn   := StrReplace(this.SpkIconPathOn,   "\icons\spk_on.ico", "\icons\" iconTheme "\spk_on.ico")
this.SpkIconPathOff  := StrReplace(this.SpkIconPathOff,  "\icons\spk_off.ico","\icons\" iconTheme "\spk_off.ico")
}
static TaskbarUsesLightTheme() {
return RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "SystemUsesLightTheme", 0) = 1
}
static Init() {
replacedTrayMuteStartup := this.MigrateFromTrayMute()
this.LoadSettings()
if replacedTrayMuteStartup {
this.RunOnStart := true                 ; TrayMute started with Windows, so HushDot does too
this.SaveSettings()
}
I18n.Load(this.Language)
this.Language := I18n.Code
try I18n.EnsureEnglishFile()
A_IconHidden := !this.ShowTrayMic
this.ApplyTheme()
this.EnumerateDevices()
this.SyncAllGroups()
this.SetupTray()
try this.RefreshMicUsers()
this.UpdateState()
this.RegisterHotkeys()
if (this.EnableMiniWindow)
this.ShowMiniWindow()
SetTimer((*) => this.UpdateState(), 1000)
SetTimer((*) => MicController.CheckUsageIndicators(), 2000)
this.SetupSpeakerTray()
OnMessage(0x004A, ObjBindMethod(this, "OnCopyData"))       ; WM_COPYDATA from the camera helper
if this.ShowTrayCam
this.StartSensorHelper()
try this.RefreshCamUsers()
this.SetupCameraTray()
OnMessage(DllCall("RegisterWindowMessage", "Str", "TaskbarCreated", "UInt"), (*) => MicController.OnTaskbarCreated())
OnMessage(0x0219, (wp, lp, *) => MicController.OnDeviceChangeMsg(wp, lp))
OnMessage(0x0404, ObjBindMethod(this, "OnMicTrayNotify"))   ; AHK_NOTIFYICON: the microphone icon
this.ExitHandler := ObjBindMethod(this, "OnExitHandler")
OnExit((*) => MicController.OnExitHandler())
; The startup shortcut passes --autostart. Refresh it so shortcuts made by older versions get it.
autostart := false
for arg in A_Args {
if (arg = "--autostart")
autostart := true
}
if this.RunOnStart
try this.ApplyStartup(true)
; Started by hand: there is no window, and new tray icons start hidden behind the ^ arrow,
; so say where HushDot is. Not shown when Windows starts it.
if !autostart
SetTimer(() => MicController.ShowStartupNotice(), -1200)
}
; ---- Upgrade from TrayMute (the name of HushDot up to v1.4) ---------------------------
; Runs once per start, before the settings are read. Settings are copied, not moved, so the old
; version keeps working. Returns true when TrayMute's startup shortcut was replaced.
static MigrateFromTrayMute() {
oldDirs := [A_ScriptDir]
oldLink := A_Startup "\TrayMute.lnk"
replaced := false
; A copy run straight from a zip (extracted to the temp folder) must not take over startup.
fromTemp := InStr(A_ScriptDir "\", A_Temp "\") = 1
if FileExist(oldLink) {
target := "", workDir := "", args := ""
try FileGetShortcut(oldLink, &target, &workDir, &args)
; Only a shortcut that starts TrayMute (TrayMute.exe, or TrayMute.ahk through AutoHotkey).
if (target ~= "i)\\TrayMute\.exe$" || args ~= "i)TrayMute\.ahk") {
if (workDir != "")
oldDirs.Push(workDir)
if !fromTemp {
try {
FileDelete(oldLink)
replaced := true
}
}
}
}
; Settings next to the program (also in the folder the old shortcut pointed to), or in
; %APPDATA% when HushDot's own folder is not writable (e.g. Program Files).
newIni := A_ScriptDir "\HushDot.ini"
newAppIni := A_AppData "\HushDot\HushDot.ini"
if (!FileExist(newIni) && !FileExist(newAppIni)) {
oldIni := ""
for dir in oldDirs {
if FileExist(dir "\TrayMute.ini") {
oldIni := dir "\TrayMute.ini"
break
}
}
if (oldIni = "" && FileExist(A_AppData "\TrayMute\TrayMute.ini"))
oldIni := A_AppData "\TrayMute\TrayMute.ini"
if (oldIni != "") {
try FileCopy(oldIni, newIni, 0)
if !FileExist(newIni) {
try {
DirCreate(A_AppData "\HushDot")
FileCopy(oldIni, newAppIni, 0)
}
}
}
}
this.CloseRunningTrayMute()
return replaced
}
; Asks a running TrayMute (script or exe) to exit, so the two apps don't run side by side.
static CloseRunningTrayMute() {
prev := A_DetectHiddenWindows
DetectHiddenWindows(true)
windows := []
try windows := WinGetList("ahk_class AutoHotkey")
for hwnd in windows {
; A window may close while we look at it: one failure must not stop the others.
try {
if (hwnd != A_ScriptHwnd && WinGetTitle(hwnd) ~= "i)\\TrayMute\.(ahk|exe)\b")
PostMessage(0x0111, 65307, , , hwnd)    ; the tray menu's Exit command
}
}
DetectHiddenWindows(prev)
}
static DetermineIniPath() {
localIni := A_ScriptDir "\HushDot.ini"
appDataDir := A_AppData "\HushDot"
appDataIni := appDataDir "\HushDot.ini"
portableMarker := A_ScriptDir "\.portable"
if (FileExist(portableMarker) && this.TestFileWrite(localIni))
return localIni
if (!this.IsProtectedDirectory(A_ScriptDir) && this.TestFileWrite(localIni))
return localIni
if !DirExist(appDataDir) {
try DirCreate(appDataDir)
}
if (!FileExist(appDataIni) && FileExist(localIni)) {
try FileCopy(localIni, appDataIni, 0)
}
if this.TestFileWrite(appDataIni)
return appDataIni
return localIni
}
static IsProtectedDirectory(dir) {
if (dir = "")
return false
dir := RTrim(dir, "\")
checkDirs := [
EnvGet("ProgramFiles"),
EnvGet("ProgramFiles(x86)"),
EnvGet("ProgramW6432"),
A_WinDir
]
for p in checkDirs {
if (p != "" && InStr(dir, p) = 1)
return true
}
return false
}
static TestFileWrite(filePath) {
if (filePath = "")
return false
try {
if FileExist(filePath) {
f := FileOpen(filePath, "a-wd")
if IsObject(f) {
f.Close()
return true
}
} else {
dir := RegExReplace(filePath, "\\[^\\]+$", "")
if (dir != "" && !DirExist(dir)) {
try DirCreate(dir)
}
testFile := (dir != "" ? dir : A_ScriptDir) "\~hd_perm_test_" A_TickCount ".tmp"
f := FileOpen(testFile, "w-wd")
if IsObject(f) {
f.Close()
try FileDelete(testFile)
return true
}
}
} catch {
return false
}
return false
}
static GetRelativeIconPath(path) {
if (path = "")
return ""
if (InStr(path, A_ScriptDir "\") = 1)
return SubStr(path, StrLen(A_ScriptDir) + 2)
return path
}
static NotifySettingsSaved() {
if (this.SettingsSavedLbl != "") {
try {
this.SettingsSavedLbl.Value := T("settings.saved", FormatTime(A_Now, "HH:mm:ss"))
SetTimer(() => this.ResetSettingsSavedLbl(), -3000)
}
}
}
static ResetSettingsSavedLbl() {
if (this.SettingsSavedLbl != "") {
try this.SettingsSavedLbl.Value := T("settings.autoSave")
}
}
static LoadSettings() {
this.IniPath := this.DetermineIniPath()
if !FileExist(this.IniPath)
return
try {
defaultUnmute := A_ScriptDir "\icons\light\unmute.ico"
defaultMute   := A_ScriptDir "\icons\light\mute.ico"
defaultSpkOn  := A_ScriptDir "\icons\light\spk_on.ico"
defaultSpkOff := A_ScriptDir "\icons\light\spk_off.ico"
rawUnmuted := IniRead(this.IniPath, "Icons", "UnmutedPath", defaultUnmute)
this.IconPathUnmuted := this.ResolveIconPath(rawUnmuted)
this.IconIdxUnmuted  := Integer(IniRead(this.IniPath, "Icons", "UnmutedIndex", 0))
rawMuted := IniRead(this.IniPath, "Icons", "MutedPath", defaultMute)
this.IconPathMuted   := this.ResolveIconPath(rawMuted)
this.IconIdxMuted    := Integer(IniRead(this.IniPath, "Icons", "MutedIndex", 0))
rawSpkOn := IniRead(this.IniPath, "SpkIcons", "OnPath", defaultSpkOn)
this.SpkIconPathOn   := this.ResolveIconPath(rawSpkOn)
this.SpkIconIdxOn    := Integer(IniRead(this.IniPath, "SpkIcons", "OnIndex", 0))
rawSpkOff := IniRead(this.IniPath, "SpkIcons", "OffPath", defaultSpkOff)
this.SpkIconPathOff  := this.ResolveIconPath(rawSpkOff)
this.SpkIconIdxOff   := Integer(IniRead(this.IniPath, "SpkIcons", "OffIndex", 0))
this.MicShortcutKey       := this.CleanShortcutKey(IniRead(this.IniPath, "Settings", "MicShortcutKey",  "#!m"))
this.SpkShortcutKey       := this.CleanShortcutKey(IniRead(this.IniPath, "Settings", "SpkShortcutKey",  "#!s"))
this.EnableMiniWindow     := IniRead(this.IniPath, "Settings", "MiniWindow",       "0") = "1"
this.DarkMode             := IniRead(this.IniPath, "Settings", "DarkMode",         "0") = "1"
this.MiniWindowSize       := Integer(IniRead(this.IniPath, "Settings", "MiniWindowSize", "120"))
this.MiniWindowBorder     := IniRead(this.IniPath, "Settings", "MiniWindowBorder", "0") = "1"
this.ShowMiniMicIcon      := IniRead(this.IniPath, "Settings", "ShowMicIcon",      "1") = "1"
this.ShowMiniSpkIcon      := IniRead(this.IniPath, "Settings", "ShowSpkIcon",      "1") = "1"
this.RunOnStart           := IniRead(this.IniPath, "Settings", "RunOnStart",       "0") = "1"
this.MuteAllMics          := IniRead(this.IniPath, "Settings", "MuteAllMics",      "1") = "1"
this.MuteAllSpeakers      := IniRead(this.IniPath, "Settings", "MuteAllSpeakers",  "1") = "1"
this.ShowTrayMic          := IniRead(this.IniPath, "Settings", "TrayMic",          "1") = "1"
this.ShowTraySpk          := IniRead(this.IniPath, "Settings", "TraySpk",          "1") = "1"
this.ShowTrayCam          := IniRead(this.IniPath, "Settings", "TrayCam",          "1") = "1"
this.ShowStartupBox       := IniRead(this.IniPath, "Settings", "StartupNotice",    "1") = "1"
this.Language             := IniRead(this.IniPath, "Settings", "Language",         "en")
if (this.VisibleTrayIconCount() = 0)        ; never leave the app without any tray icon
this.ShowTrayMic := true
this.LoadGroupState(this.MicAll)
this.LoadGroupState(this.SpkAll)
this.CurrentMicName       := IniRead(this.IniPath, "Settings", "SelectedMic",  "")
this.CurrentSpeakerName   := IniRead(this.IniPath, "Settings", "SelectedSpk",  "")
this.MiniWindowSavedX     := IniRead(this.IniPath, "Settings", "MiniWindowX", "")
this.MiniWindowSavedY     := IniRead(this.IniPath, "Settings", "MiniWindowY", "")
if (this.MiniWindowSavedX != "")
this.MiniWindowSavedX := Integer(this.MiniWindowSavedX)
if (this.MiniWindowSavedY != "")
this.MiniWindowSavedY := Integer(this.MiniWindowSavedY)
}
}
static SaveSettings() {
if (this.IniPath = "" || !this.TestFileWrite(this.IniPath)) {
this.IniPath := this.DetermineIniPath()
}
try {
this.WriteSettings(this.IniPath)
} catch {
appDataDir := A_AppData "\HushDot"
if !DirExist(appDataDir)
try DirCreate(appDataDir)
this.IniPath := appDataDir "\HushDot.ini"
try this.WriteSettings(this.IniPath)
}
; The .ini may have moved (e.g. to %APPDATA%); keep the mute state with it.
this.SaveGroupState(this.MicAll)
this.SaveGroupState(this.SpkAll)
}
static WriteSettings(path) {
IniWrite(this.GetRelativeIconPath(this.IconPathUnmuted), path, "Icons", "UnmutedPath")
IniWrite(this.IconIdxUnmuted,  path, "Icons", "UnmutedIndex")
IniWrite(this.GetRelativeIconPath(this.IconPathMuted),   path, "Icons", "MutedPath")
IniWrite(this.IconIdxMuted,    path, "Icons", "MutedIndex")
IniWrite(this.GetRelativeIconPath(this.SpkIconPathOn),   path, "SpkIcons", "OnPath")
IniWrite(this.SpkIconIdxOn,    path, "SpkIcons", "OnIndex")
IniWrite(this.GetRelativeIconPath(this.SpkIconPathOff),  path, "SpkIcons", "OffPath")
IniWrite(this.SpkIconIdxOff,   path, "SpkIcons", "OffIndex")
IniWrite(this.MicShortcutKey,      path, "Settings", "MicShortcutKey")
IniWrite(this.SpkShortcutKey,      path, "Settings", "SpkShortcutKey")
IniWrite(this.EnableMiniWindow ? "1" : "0", path, "Settings", "MiniWindow")
IniWrite(this.DarkMode ? "1" : "0",         path, "Settings", "DarkMode")
IniWrite(this.MiniWindowSize,       path, "Settings", "MiniWindowSize")
IniWrite(this.MiniWindowBorder ? "1" : "0", path, "Settings", "MiniWindowBorder")
IniWrite(this.ShowMiniMicIcon ? "1" : "0",  path, "Settings", "ShowMicIcon")
IniWrite(this.ShowMiniSpkIcon ? "1" : "0",  path, "Settings", "ShowSpkIcon")
IniWrite(this.RunOnStart ? "1" : "0",       path, "Settings", "RunOnStart")
IniWrite(this.MuteAllMics ? "1" : "0",      path, "Settings", "MuteAllMics")
IniWrite(this.MuteAllSpeakers ? "1" : "0",  path, "Settings", "MuteAllSpeakers")
IniWrite(this.ShowTrayMic ? "1" : "0",      path, "Settings", "TrayMic")
IniWrite(this.ShowTraySpk ? "1" : "0",      path, "Settings", "TraySpk")
IniWrite(this.ShowTrayCam ? "1" : "0",      path, "Settings", "TrayCam")
IniWrite(this.ShowStartupBox ? "1" : "0",   path, "Settings", "StartupNotice")
IniWrite(this.Language,                path, "Settings", "Language")
IniWrite(this.CurrentMicName,          path, "Settings", "SelectedMic")
IniWrite(this.CurrentSpeakerName,      path, "Settings", "SelectedSpk")
IniWrite(this.MiniWindowSavedX,        path, "Settings", "MiniWindowX")
IniWrite(this.MiniWindowSavedY,        path, "Settings", "MiniWindowY")
}
static JoinIds(arr) {
ids := ""
for id in arr
ids .= (ids = "" ? "" : "|") id
return ids
}
static LoadGroupState(g) {
g.Active := IniRead(this.IniPath, g.Section, "Active", "0") = "1"
ids := IniRead(this.IniPath, g.Section, "RestoreIds", "")
g.RestoreIds := ids = "" ? [] : StrSplit(ids, "|")
ids := IniRead(this.IniPath, g.Section, "PendingIds", "")
g.PendingIds := ids = "" ? [] : StrSplit(ids, "|")
}
static SaveGroupState(g) {
try {
IniWrite(g.Active ? "1" : "0", this.IniPath, g.Section, "Active")
IniWrite(this.JoinIds(g.RestoreIds), this.IniPath, g.Section, "RestoreIds")
IniWrite(this.JoinIds(g.PendingIds), this.IniPath, g.Section, "PendingIds")
}
}
; Map of active endpoint name -> data flow (0 = output, 1 = input, 2 = same name used by both).
static GetActiveEndpointFlows() {
flows := Map()
pkey := Buffer(20)
DllCall("ole32\CLSIDFromString", "Str", "{a45c254e-df1c-4efd-8020-67d146a850e0}", "Ptr", pkey)
NumPut("UInt", 14, pkey, 16)
enumr := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
ComCall(3, enumr, "Int", 2, "UInt", 1, "Ptr*", &pColl := 0)
coll := ComValue(13, pColl)
ComCall(3, coll, "UInt*", &count := 0)
loop count {
try {
ComCall(4, coll, "UInt", A_Index - 1, "Ptr*", &pDev := 0)
dev := ComValue(13, pDev)
ComCall(4, dev, "UInt", 0, "Ptr*", &pStore := 0)
store := ComValue(13, pStore)
pv := Buffer(24, 0)
ComCall(5, store, "Ptr", pkey, "Ptr", pv)
name := NumGet(pv, 0, "UShort") = 31 ? StrGet(NumGet(pv, 8, "Ptr"), "UTF-16") : ""
DllCall("ole32\PropVariantClear", "Ptr", pv)
if (name = "")
continue
ep := ComObjQuery(dev, "{1BE09788-6894-4089-8586-9A2A6C265AC5}")
ComCall(3, ep, "Int*", &flow := -1)
flows[name] := (flows.Has(name) && flows[name] != flow) ? 2 : flow
}
}
return flows
}
; Endpoint ID (e.g. "{0.0.0.00000000}.{guid}") of the active device with this exact name.
static GetEndpointIdByName(flow, name) {
pkey := Buffer(20)
DllCall("ole32\CLSIDFromString", "Str", "{a45c254e-df1c-4efd-8020-67d146a850e0}", "Ptr", pkey)
NumPut("UInt", 14, pkey, 16)
enumr := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
ComCall(3, enumr, "Int", flow, "UInt", 1, "Ptr*", &pColl := 0)
coll := ComValue(13, pColl)
ComCall(3, coll, "UInt*", &count := 0)
loop count {
try {
ComCall(4, coll, "UInt", A_Index - 1, "Ptr*", &pDev := 0)
dev := ComValue(13, pDev)
ComCall(4, dev, "UInt", 0, "Ptr*", &pStore := 0)
store := ComValue(13, pStore)
pv := Buffer(24, 0)
ComCall(5, store, "Ptr", pkey, "Ptr", pv)
devName := NumGet(pv, 0, "UShort") = 31 ? StrGet(NumGet(pv, 8, "Ptr"), "UTF-16") : ""
DllCall("ole32\PropVariantClear", "Ptr", pv)
if (devName != name)
continue
ComCall(5, dev, "Ptr*", &pId := 0)
id := StrGet(pId, "UTF-16")
DllCall("ole32\CoTaskMemFree", "Ptr", pId)
return id
}
}
return ""
}
; Makes an output the Windows default for playback (console and multimedia roles), so apps
; playing to the default device (browsers, players) move to it. The communication device used
; for calls is left alone. Uses IPolicyConfig: not officially documented, but stable since
; Windows Vista and used by common audio switchers.
static SetWindowsDefaultOutput(name) {
id := this.GetEndpointIdByName(0, name)
if (id = "")
throw Error(T("notify.outputNotFound", name))
this.SetDefaultEndpointRoles(id, 2)                ; eConsole, eMultimedia
}
; Makes a microphone the Windows default for every role, communications included: call apps
; record from the communication device, so a mic left there would still hear the user while
; HushDot shows the chosen one as muted.
static SetWindowsDefaultInput(name) {
id := this.GetEndpointIdByName(1, name)
if (id = "")
throw Error(T("notify.inputNotFound", name))
this.SetDefaultEndpointRoles(id, 3)                ; eConsole, eMultimedia, eCommunications
}
; IPolicyConfig::SetDefaultEndpoint for roles 0 .. roleCount-1.
static SetDefaultEndpointRoles(id, roleCount) {
pc := ComObject("{870AF99C-171D-4F9E-AF0D-E63DF40C2BC9}", "{F8679F50-850A-41CF-9C72-430F290290C8}")
loop roleCount
ComCall(13, pc, "WStr", id, "Int", A_Index - 1)
}
; Called when the user picks a speaker in Settings or Show Controls. Debounced: scrolling the
; list with the arrow keys or mouse wheel fires a change for every device, so Windows is only
; switched once the selection has settled.
static ApplySpeakerChoice(name) {
this.PendingSpeakerChoice := name
if !this.SpeakerChoiceTimer
this.SpeakerChoiceTimer := ObjBindMethod(this, "CommitSpeakerChoice")
SetTimer(this.SpeakerChoiceTimer, -350)
}
static CommitSpeakerChoice() {
try {
this.SetWindowsDefaultOutput(this.PendingSpeakerChoice)
} catch as e {
MicController.Notify(T("notify.outputFailed", e.Message), this.AppName, "Icon!")
}
}
; Same as ApplySpeakerChoice, for the microphone picked in the menu, Settings or Show Controls.
static ApplyMicChoice(name) {
this.PendingMicChoice := name
if !this.MicChoiceTimer
this.MicChoiceTimer := ObjBindMethod(this, "CommitMicChoice")
SetTimer(this.MicChoiceTimer, -350)
}
static CommitMicChoice() {
try {
this.SetWindowsDefaultInput(this.PendingMicChoice)
} catch as e {
MicController.Notify(T("notify.inputFailed", e.Message), this.AppName, "Icon!")
}
}
static EnumerateDevices() {
this.AvailableMics.Clear()
this.AvailableSpeakers.Clear()
; Classify by the data flow Windows reports, not by English words in the name, so
; "Fones de ouvido" or a Bluetooth "Headset" output are listed correctly. AutoHotkey's
; device numbers also include unplugged/disconnected devices, which are skipped here.
; The old name rules remain as the fallback if the lookup fails or a name is ambiguous.
flows := ""
try flows := this.GetActiveEndpointFlows()
loop 64 {
try {
devName := SoundGetName(, A_Index)
flow := -1
if IsObject(flows) {
if !flows.Has(devName)
continue
flow := flows[devName]
}
if (flow = 0 || flow = 1) {
isMic := flow = 1 && !(devName ~= "i)(Stereo Mix)")
isSpk := flow = 0
} else {
isMic := (devName ~= "i)(Microphone|Headset|Input|Mic|Array)") && !(devName ~= "i)(Stereo Mix)")
isSpk := (devName ~= "i)(Speaker|Headphone|Output|Realtek|HDMI|Display Audio|Audio Out)") && !(devName ~= "i)(Microphone|Input|Mic)")
}
if isMic {
try {
SoundGetMute(, A_Index)
this.AvailableMics[devName] := A_Index
}
}
if isSpk {
try {
SoundGetMute(, A_Index)
this.AvailableSpeakers[devName] := A_Index
}
}
}
}
this.ValidateMicSelection()
this.ValidateSpeakerSelection()
}
static ValidateMicSelection() {
if this.AvailableMics.Count > 0 {
for name, id in this.AvailableMics {
if (this.CurrentMicName = name || this.CurrentMicName = id || (this.CurrentMicId != "" && this.CurrentMicId = id)) {
this.CurrentMicName := name
this.CurrentMicId   := id
return
}
}
if (this.CurrentMicName != "") {
for name, id in this.AvailableMics {
if InStr(name, this.CurrentMicName) || InStr(this.CurrentMicName, name) {
this.CurrentMicName := name
this.CurrentMicId   := id
return
}
}
}
for name, id in this.AvailableMics {
this.CurrentMicName := name
this.CurrentMicId   := id
break
}
} else {
this.CurrentMicName := ""
this.CurrentMicId   := ""
}
}
static ValidateSpeakerSelection() {
if this.AvailableSpeakers.Count > 0 {
for name, id in this.AvailableSpeakers {
if (this.CurrentSpeakerName = name || this.CurrentSpeakerName = id || (this.CurrentSpeakerId != "" && this.CurrentSpeakerId = id)) {
this.CurrentSpeakerName := name
this.CurrentSpeakerId   := id
return
}
}
try {
defPlay := SoundGetName()
for name, id in this.AvailableSpeakers {
if (name = defPlay || InStr(name, defPlay) || InStr(defPlay, name)) {
this.CurrentSpeakerName := name
this.CurrentSpeakerId   := id
return
}
}
}
if (this.CurrentSpeakerName != "") {
for name, id in this.AvailableSpeakers {
if InStr(name, this.CurrentSpeakerName) || InStr(this.CurrentSpeakerName, name) {
this.CurrentSpeakerName := name
this.CurrentSpeakerId   := id
return
}
}
}
for name, id in this.AvailableSpeakers {
this.CurrentSpeakerName := name
this.CurrentSpeakerId   := id
break
}
} else {
this.CurrentSpeakerName := ""
this.CurrentSpeakerId   := ""
}
}
static SetupTray() {
A_TrayMenu.Delete()
menuTitle := this.AppName " v" this.Version
A_TrayMenu.Add(menuTitle, (*) => this.ShowGUI())
A_TrayMenu.Disable(menuTitle)
this.SafeMenuSetIcon(A_TrayMenu, menuTitle, "shell32.dll", 28)
A_TrayMenu.Add()
A_TrayMenu.Add(this.M("menu.toggleMic"), (*) => this.ToggleMicMute())
this.SafeMenuSetIcon(A_TrayMenu, this.M("menu.toggleMic"), this.IconPathUnmuted, this.IconIdxUnmuted)
A_TrayMenu.Add(this.M("menu.toggleSpk"), (*) => this.ToggleSpeakerMute())
this.SafeMenuSetIcon(A_TrayMenu, this.M("menu.toggleSpk"), this.SpkIconPathOn, this.SpkIconIdxOn)
A_TrayMenu.Add()
A_TrayMenu.Add(this.M("menu.soundSettings"), (*) => Run("ms-settings:sound"))
this.SafeMenuSetIcon(A_TrayMenu, this.M("menu.soundSettings"), "shell32.dll", 278)
A_TrayMenu.Add(this.M("menu.micPrivacy"), (*) => Run("ms-settings:privacy-microphone"))
this.SafeMenuSetIcon(A_TrayMenu, this.M("menu.micPrivacy"), "shell32.dll", 48)
A_TrayMenu.Add()
this.AddCommonMenuItems(A_TrayMenu)
A_TrayMenu.Default    := this.M("menu.toggleMic")
A_TrayMenu.ClickCount := 1
this.UpdateTrayMenuIcons()
}
static CleanShortcutKey(key) {
key := Trim(key)
key := RegExReplace(key, "[{}]", "")
return key
}
static RegisterSingleHotkey(key, callback) {
cleanKey := this.CleanShortcutKey(key)
if (cleanKey = "")
return false
try {
Hotkey(cleanKey, callback, "On")
return true
} catch as err1 {
if !InStr(cleanKey, "$") {
try {
Hotkey("$" . cleanKey, callback, "On")
return true
} catch as err2 {
}
}
MicController.Notify(T("notify.hotkeyError", cleanKey), this.AppName, "Icon!")
return false
}
}
static UnregisterSingleHotkey(key) {
cleanKey := this.CleanShortcutKey(key)
if (cleanKey = "")
return
try Hotkey(cleanKey, "Off")
try Hotkey("$" . cleanKey, "Off")
}
static RegisterHotkeys() {
if (this.MicShortcutKey != "")
this.RegisterSingleHotkey(this.MicShortcutKey, (*) => this.ToggleMicMute())
if (this.SpkShortcutKey != "")
this.RegisterSingleHotkey(this.SpkShortcutKey, (*) => this.ToggleSpeakerMute())
}
static ReRegisterHotkeys(newMicKey, newSpkKey) {
cleanNewMic := this.CleanShortcutKey(newMicKey)
cleanNewSpk := this.CleanShortcutKey(newSpkKey)
if (this.MicShortcutKey != "")
this.UnregisterSingleHotkey(this.MicShortcutKey)
if (this.SpkShortcutKey != "")
this.UnregisterSingleHotkey(this.SpkShortcutKey)
this.MicShortcutKey := cleanNewMic
this.SpkShortcutKey := cleanNewSpk
if (this.MicShortcutKey != "")
this.RegisterSingleHotkey(this.MicShortcutKey, (*) => this.ToggleMicMute())
if (this.SpkShortcutKey != "")
this.RegisterSingleHotkey(this.SpkShortcutKey, (*) => this.ToggleSpeakerMute())
}
static OnDeviceChangeMsg(wParam, lParam) {
SetTimer(() => MicController.AutoRefreshDevices(), -400)
}
static AutoRefreshDevices() {
this.EnumerateDevices()
this.SyncAllGroups()
this.ValidateMicSelection()
this.ValidateSpeakerSelection()
this.UpdateTrayMenuIcons()
this.UpdateSpeakerTrayIcon()
this.UpdateState()
this.RefreshSettingsDevices()
if (this.MainGui != "")
this.UpdateGui()
}
static RefreshSettingsDevices() {
if (this.SettingsGui = "" || this.SettingsDdMic = "" || this.SettingsDdSpk = "")
return
try {
this.SettingsDdMic.Delete()
this.SettingsDdMic.Add(this.DeviceList(this.AvailableMics, this.CurrentMicName, this.CurrentMicId, "device.noMic", &selMicIdx))
this.SettingsDdMic.Choose(selMicIdx)
if (this.SettingsLblMicStatus != "")
this.SettingsLblMicStatus.Value := this.Ui(T("device.active", this.GetMicDisplayName()))
}
try {
this.SettingsDdSpk.Delete()
this.SettingsDdSpk.Add(this.DeviceList(this.AvailableSpeakers, this.CurrentSpeakerName, this.CurrentSpeakerId, "device.noSpk", &selSpkIdx))
this.SettingsDdSpk.Choose(selSpkIdx)
if (this.SettingsLblSpkStatus != "")
this.SettingsLblSpkStatus.Value := this.Ui(T("device.active", this.GetSpkDisplayName()))
}
}
; Names for a device drop-down list, and (in selIdx) the position of the selected device.
static DeviceList(devices, curName, curId, emptyKey, &selIdx) {
list := [], selIdx := 1
for name, id in devices {
list.Push(name)
if (name = curName || id = curName || (curId != "" && id = curId))
selIdx := list.Length
}
if (list.Length = 0)
list.Push(T(emptyKey))
return list
}
static GetMicDisplayName() {
if (this.CurrentMicName != "")
return this.CurrentMicName
for name, id in this.AvailableMics {
if (id = this.CurrentMicId)
return name
}
return T("device.noMicSelected")
}
static GetSpkDisplayName() {
if (this.CurrentSpeakerName != "")
return this.CurrentSpeakerName
for name, id in this.AvailableSpeakers {
if (id = this.CurrentSpeakerId)
return name
}
return T("device.noSpkSelected")
}
static ToggleMicMute() {
; Not interruptible by the 1-second timer while the mute state changes.
Critical
try {
target := this.CurrentMicId != "" ? this.CurrentMicId : this.CurrentMicName
if this.ToggleAllInGroup(this.MicAll, this.MuteAllMics, target) {
this.UpdateState()
return
}
if (target = "") {
this.AutoRefreshDevices()
target := this.CurrentMicId != "" ? this.CurrentMicId : this.CurrentMicName
}
if (target = "")
throw Error(T("notify.noMicDevice"))
cur := SoundGetMute(, target)
SoundSetMute(!cur,, target)
this.UpdateState()
} catch as e {
MicController.Notify(T("notify.micError", e.Message), this.AppName, "Icon!")
}
}
; ---- Microphone in-use indicator ----------------------------------------------------
; Runs every 2 s. Refreshes the icon right away when the set of apps changes.
static CheckUsageIndicators() {
micChanged := false, camChanged := false
try this.CheckSensorHelper()
try micChanged := this.RefreshMicUsers()
if this.ShowTrayCam
try camChanged := this.RefreshCamUsers()
if micChanged
this.UpdateState()
if camChanged
this.UpdateCameraTrayIcon()
}
; Returns true when the list of apps using a microphone changed.
static RefreshMicUsers() {
found := Map()
found.CaseSense := "Off"
; 1) The per-app flags Windows keeps for its own microphone privacy indicator
;    (covers Store apps, desktop programs and system services).
this.CollectCapabilityUsers("microphone", found)
; 2) Live capture sessions, per process.
try {
for name in this.GetCaptureSessionApps()
found[name] := true
}
list := []
for name in found
list.Push(name)
changed := this.JoinNames(list) != this.JoinNames(this.MicUsers)
this.MicUsers := list
return changed
}
; Returns true when the camera users or the Camera app state changed. The helper's live list is
; used when it is running; otherwise the Windows privacy records (which recent Windows 11
; versions no longer update).
static RefreshCamUsers() {
Critical                                ; not interrupted by a helper message halfway through
if this.CamHelperActive {
list := this.CamHelperUsers
} else {
found := Map()
found.CaseSense := "Off"
this.CollectCapabilityUsers("webcam", found)
list := []
for name in found
list.Push(name)
}
appOpen := ProcessExist("WindowsCamera.exe") != 0
changed := appOpen != this.CamAppOpen || this.JoinNames(list) != this.JoinNames(this.CamUsers)
this.CamUsers := list
this.CamAppOpen := appOpen
return changed
}
; ---- Camera helper (HushDot.Sensors.exe) --------------------------------------------
; Starts the helper, which reports camera users through the Windows sensor activity API.
; Without it (file missing or blocked) the camera falls back to the privacy records.
static StartSensorHelper() {
if (this.SensorHelperPid && ProcessExist(this.SensorHelperPid))
return
helper := A_ScriptDir "\HushDot.Sensors.exe"
if !FileExist(helper)
return
try {
Run('"' helper '" ' A_ScriptHwnd, A_ScriptDir, "Hide", &pid)
this.SensorHelperPid := pid
}
}
static StopSensorHelper() {
pid := this.SensorHelperPid
this.SensorHelperPid := 0
this.CamHelperActive := false
this.CamHelperUsers := []
; Only close it if that PID still belongs to the helper (PIDs are reused).
if (pid && ProcessExist(pid)) {
try {
if (ProcessGetName(pid) = "HushDot.Sensors.exe")
ProcessClose(pid)
}
}
}
; Called every 2 s: if the helper died, fall back to the privacy records and restart it a
; few times.
static CheckSensorHelper() {
if (!this.ShowTrayCam || !this.SensorHelperPid || ProcessExist(this.SensorHelperPid))
return
this.SensorHelperPid := 0
this.CamHelperActive := false
this.CamHelperUsers := []
if (this.SensorHelperRestarts < 3) {
this.SensorHelperRestarts += 1
this.StartSensorHelper()
}
}
; WM_COPYDATA "CAM|app1.exe,app2.exe" from the helper, sent whenever the list changes.
; Only accepted while our own helper is running, so another program cannot switch off the
; fallback with a fake message. Reads exactly cbData bytes.
static OnCopyData(wParam, lParam, msg, hwnd) {
if (hwnd != A_ScriptHwnd || !this.SensorHelperPid || NumGet(lParam, 0, "UPtr") != 0x544D)
return
size := NumGet(lParam, A_PtrSize, "UInt")
if (size < 8 || size > 65536)
return
text := RTrim(StrGet(NumGet(lParam, A_PtrSize * 2, "Ptr"), size // 2, "UTF-16"), Chr(0))
if (SubStr(text, 1, 4) != "CAM|")
return
this.SensorHelperRestarts := 0          ; the helper is healthy
list := []
for name in StrSplit(SubStr(text, 5), ",") {
if (name != "")
list.Push(this.FriendlyAppName(name))
}
this.CamHelperUsers := list
this.CamHelperActive := true
if this.RefreshCamUsers()
this.UpdateCameraTrayIcon()
return true
}
; capability: "microphone" or "webcam" (Windows privacy records, read-only).
static CollectCapabilityUsers(capability, found) {
for root in ["HKCU", "HKLM"] {
base := "Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\" capability
this.CollectConsentUsers(root, base, found)
this.CollectConsentUsers(root, base "\NonPackaged", found)
}
}
; Readable names for a few Store apps; drops the numeric publisher prefix of others.
static FriendlyAppName(name) {
static known := Map("Microsoft.WindowsCamera", "Windows Camera", "WindowsCamera.exe", "Windows Camera", "MSTeams", "Microsoft Teams")
if known.Has(name)
return known[name]
return RegExReplace(name, "^[0-9A-F]{8}\.")
}
static CollectConsentUsers(root, key, found) {
try {
Loop Reg, root "\" key, "K" {
name := A_LoopRegName
if (name = "NonPackaged")
continue
try {
stop  := this.RegReadQword(root, key "\" name, "LastUsedTimeStop")
start := this.RegReadQword(root, key "\" name, "LastUsedTimeStart")
} catch {
continue
}
; In use = started and not stopped yet. After a power loss or crash Windows may never
; write the stop time, so only trust entries started since the last boot.
if (stop != 0 || start = 0 || start < this.BootFileTime())
continue
if InStr(name, "#") {
name := RegExReplace(name, ".*#")              ; desktop program: exe path with # for \
if !ProcessExist(name)                         ; stale entry: the program is not running
continue
} else {
name := RegExReplace(name, "_[a-z0-9]{13}$")   ; Store app: drop the publisher id
}
found[this.FriendlyAppName(name)] := true
}
}
}
; Boot time as a FILETIME (100 ns units since 1601), the format of the registry timestamps.
static BootFileTime() {
DllCall("GetSystemTimeAsFileTime", "Int64*", &now := 0)
return now - DllCall("GetTickCount64", "Int64") * 10000
}
; AutoHotkey's RegRead cannot read REG_QWORD values, so call the Windows API directly.
static RegReadQword(root, subKey, valueName) {
hRoot := root = "HKLM" ? -2147483646 : -2147483647   ; HKEY_LOCAL_MACHINE / HKEY_CURRENT_USER
buf := Buffer(8, 0), size := 8
r := DllCall("advapi32\RegGetValueW", "Ptr", hRoot, "Str", subKey, "Str", valueName
, "UInt", 0x48, "Ptr", 0, "Ptr", buf, "UInt*", &size, "UInt")      ; RRF_RT_QWORD
if (r != 0)
throw OSError(r)
return NumGet(buf, 0, "Int64")
}
; Processes with an active audio session on any microphone.
static GetCaptureSessionApps() {
apps := []
iidSM2 := Buffer(16)
DllCall("ole32\CLSIDFromString", "Str", "{77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F}", "Ptr", iidSM2)
enumr := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
ComCall(3, enumr, "Int", 1, "UInt", 1, "Ptr*", &pColl := 0)
coll := ComValue(13, pColl)
ComCall(3, coll, "UInt*", &count := 0)
self := DllCall("GetCurrentProcessId", "UInt")
loop count {
try {
ComCall(4, coll, "UInt", A_Index - 1, "Ptr*", &pDev := 0)
dev := ComValue(13, pDev)
ComCall(3, dev, "Ptr", iidSM2, "UInt", 23, "Ptr", 0, "Ptr*", &pSM := 0)
sm := ComValue(13, pSM)
ComCall(5, sm, "Ptr*", &pSE := 0)
se := ComValue(13, pSE)
ComCall(3, se, "Int*", &n := 0)
loop n {
try {
ComCall(4, se, "Int", A_Index - 1, "Ptr*", &pCtl := 0)
ctl := ComValue(13, pCtl)
ComCall(3, ctl, "Int*", &state := 0)
if (state != 1)                                  ; AudioSessionStateActive
continue
c2 := ComObjQuery(ctl, "{bfb7ff88-7239-4fc9-8fa2-07c950be9c6d}")
ComCall(14, c2, "UInt*", &pid := 0)              ; IAudioSessionControl2::GetProcessId
if (pid = 0 || pid = self)
continue
name := ""
try name := ProcessGetName(pid)
apps.Push(name != "" ? name : "PID " pid)
}
}
}
}
return apps
}
; "x.ico" -> "x_inuse.ico" (same icon with the orange dot), if that file exists.
static InUseIconPath(path) {
if !(path ~= "i)\.ico$")
return ""
alt := RegExReplace(path, "i)\.ico$", "_inuse.ico")
return FileExist(alt) ? alt : ""
}
static JoinNames(arr) {
s := ""
for x in arr
s .= (s = "" ? "" : ", ") x
return s
}
; "Mute all" toggle for one group (microphones or speakers). Returns true if it handled the click.
static ToggleAllInGroup(g, enabled, fallbackTarget) {
if !(g.Active || enabled)
return false
; Speakers: the selected output was muted outside HushDot, so it is what the icon shows
; as muted; unmute it instead of muting everything.
if (g = this.SpkAll && this.SpkFollowsSelected && !g.Active && fallbackTarget != "") {
try {
if SoundGetMute(, fallbackTarget) {
SoundSetMute(false,, fallbackTarget)
return true
}
}
}
allMuted := this.AllInGroupMuted(g)
; Restore when every device is muted (also when muted outside HushDot: the gray icon
; needs only one click), or when the option was turned off while still muted.
if ((g.Active && (allMuted = 1 || !enabled)) || (enabled && allMuted = 1)) {
this.RestoreGroup(g, fallbackTarget)
return true
}
if enabled {
this.MuteGroup(g)
return true
}
return false
}
; Active endpoints of one data flow (0 = output, 1 = input) with their volume interface.
static GetEndpoints(flow) {
eps := []
enumr := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
ComCall(3, enumr, "Int", flow, "UInt", 1, "Ptr*", &pColl := 0)
coll := ComValue(13, pColl)
ComCall(3, coll, "UInt*", &count := 0)
iid := Buffer(16)
DllCall("ole32\CLSIDFromString", "Str", "{5CDF2C82-841E-4546-9722-0CF74078229A}", "Ptr", iid)
loop count {
; One failing device (e.g. unplugged mid-call) must not break the others.
try {
ComCall(4, coll, "UInt", A_Index - 1, "Ptr*", &pDev := 0)
dev := ComValue(13, pDev)
ComCall(5, dev, "Ptr*", &pId := 0)
id := StrGet(pId, "UTF-16")
DllCall("ole32\CoTaskMemFree", "Ptr", pId)
ComCall(3, dev, "Ptr", iid, "UInt", 23, "Ptr", 0, "Ptr*", &pVol := 0)
eps.Push({Id: id, Vol: ComValue(13, pVol)})
}
}
return eps
}
static EndpointIsMuted(ep) {
ComCall(15, ep.Vol, "Int*", &m := 0)
return m != 0
}
static SetEndpointMute(ep, mute) {
ComCall(14, ep.Vol, "Int", mute ? 1 : 0, "Ptr", 0)
}
static AllInGroupMuted(g) {
checked := 0
for ep in this.GetEndpoints(g.Flow) {
try {
muted := this.EndpointIsMuted(ep)
} catch {
continue
}
checked++
if !muted
return 0
}
return checked = 0 ? -1 : 1
}
static AddUniqueId(arr, id) {
for x in arr {
if (x = id)
return
}
arr.Push(id)
}
static ListHasId(arr, id) {
for x in arr {
if (x = id)
return true
}
return false
}
static MuteGroup(g) {
; Mark the state first, so a failure halfway still leaves "mute all" active.
g.Active := true
; Devices still waiting to be restored from a previous round keep their claim.
for id in g.PendingIds {
if !this.ListHasId(g.RestoreIds, id)
g.RestoreIds.Push(id)
}
g.PendingIds := []
known := Map()
for ep in this.GetEndpoints(g.Flow) {
try {
if !this.EndpointIsMuted(ep) {
this.SetEndpointMute(ep, true)
if !this.ListHasId(g.RestoreIds, ep.Id)
g.RestoreIds.Push(ep.Id)
}
; Only devices handled successfully count as known; the rest are retried by SyncGroup.
known[ep.Id] := true
}
}
g.KnownIds := known
this.SaveGroupState(g)
}
static RestoreGroup(g, fallbackTarget) {
Critical
hadList := g.RestoreIds.Length > 0
present := Map()
restored := 0
; Keep devices still waiting from an earlier round (e.g. gray-icon click while one is unplugged).
pending := g.PendingIds.Clone()
for ep in this.GetEndpoints(g.Flow) {
present[ep.Id] := true
if !this.ListHasId(g.RestoreIds, ep.Id)
continue
try {
this.SetEndpointMute(ep, false)
restored++
} catch {
this.AddUniqueId(pending, ep.Id)
}
}
; Devices unplugged while muted are restored when they come back.
for id in g.RestoreIds {
if !present.Has(id)
this.AddUniqueId(pending, id)
}
; Fallback: no list at all (muted outside HushDot, or the .ini was lost), or nothing
; on the list could be restored and every device is still muted (avoids a second click).
if (!hadList || (restored = 0 && this.AllInGroupMuted(g) = 1)) {
if (fallbackTarget != "")
try SoundSetMute(false,, fallbackTarget)
}
g.Active := false
g.RestoreIds := []
g.PendingIds := pending
g.KnownIds := Map()
this.SaveGroupState(g)
}
static MuteNewInGroup(g) {
if !g.Active
return
changed := false
for ep in this.GetEndpoints(g.Flow) {
if g.KnownIds.Has(ep.Id)
continue
try {
if !this.EndpointIsMuted(ep) {
this.SetEndpointMute(ep, true)
if !this.ListHasId(g.RestoreIds, ep.Id) {
g.RestoreIds.Push(ep.Id)
changed := true
}
}
g.KnownIds[ep.Id] := true
}
}
if changed
this.SaveGroupState(g)
}
static RestorePendingInGroup(g) {
if (g.Active || g.PendingIds.Length = 0)
return
byId := Map()
for ep in this.GetEndpoints(g.Flow)
byId[ep.Id] := ep
remaining := []
for id in g.PendingIds {
if byId.Has(id) {
try {
this.SetEndpointMute(byId[id], false)
continue
}
}
remaining.Push(id)
}
if (remaining.Length != g.PendingIds.Length) {
g.PendingIds := remaining
this.SaveGroupState(g)
}
}
static SyncGroup(g) {
; Not interruptible by a click, so a mute/restore cannot interleave with this pass.
Critical
if g.Active
this.MuteNewInGroup(g)
else
this.RestorePendingInGroup(g)
}
; Runs on startup, on device notifications and every second from UpdateState. Catches
; devices that appear without a notification (e.g. enabled in the Sound panel).
static SyncAllGroups() {
for g in [this.MicAll, this.SpkAll] {
if (g.Active || g.PendingIds.Length > 0)
try this.SyncGroup(g)
}
}
static ToggleSpeakerMute(source := "") {
; Not interruptible by the 1-second timer while the mute state changes.
Critical
try {
if (source = "tray") {
last := this.SpeakerLastToggleTime ? this.SpeakerLastToggleTime : 0
if (A_TickCount - last < 300)
return
this.SpeakerLastToggleTime := A_TickCount
}
target := this.CurrentSpeakerId != "" ? this.CurrentSpeakerId : this.CurrentSpeakerName
if this.ToggleAllInGroup(this.SpkAll, this.MuteAllSpeakers, target) {
this.UpdateState()
return
}
if (target = "") {
this.AutoRefreshDevices()
target := this.CurrentSpeakerId != "" ? this.CurrentSpeakerId : this.CurrentSpeakerName
}
if (target = "")
throw Error(T("notify.noSpkDevice"))
cur := SoundGetMute(, target)
SoundSetMute(!cur,, target)
this.UpdateState()
} catch as e {
MicController.Notify(T("notify.spkError", e.Message), this.AppName, "Icon!")
}
}
static SetupSpeakerTray() {
if (this.SpkTray = "")
this.SpkTray := ExtraTrayIcon(3, () => MicController.ToggleSpeakerMute("tray"), this.BuildSpeakerMenu()
, (hwnd) => MicController.ShowDevicePicker("spk", hwnd))
this.UpdateSpeakerTrayIcon()
}
static BuildSpeakerMenu() {
spkMenu := Menu()
spkMenu.Add(this.M("menu.toggleSpk"), (*) => this.ToggleSpeakerMute())
this.SafeMenuSetIcon(spkMenu, this.M("menu.toggleSpk"), this.SpkIconPathOn, this.SpkIconIdxOn)
spkMenu.Add(this.M("menu.toggleMic"), (*) => this.ToggleMicMute())
this.SafeMenuSetIcon(spkMenu, this.M("menu.toggleMic"), this.IconPathUnmuted, this.IconIdxUnmuted)
spkMenu.Add()
this.AddCommonMenuItems(spkMenu)
return spkMenu
}
; Show Controls, Settings and Exit, at the end of every tray icon menu.
static AddCommonMenuItems(m) {
m.Add(this.M("menu.showControls"), (*) => this.ShowGUI())
this.SafeMenuSetIcon(m, this.M("menu.showControls"), "shell32.dll", 22)
m.Add(this.M("menu.settings"), (*) => this.ShowSettings())
this.SafeMenuSetIcon(m, this.M("menu.settings"), "shell32.dll", 22)
m.Add()
m.Add(this.M("menu.exit"), (*) => MicController.OnExit())
this.SafeMenuSetIcon(m, this.M("menu.exit"), "shell32.dll", 132)
}
static UpdateSpeakerTrayIcon() {
if (this.SpkTray = "")
return
if !this.ShowTraySpk {
this.SpkTray.Hide()
return
}
idx  := this.IsSpeakerMuted ? this.SpkIconIdxOff : this.SpkIconIdxOn
path := this.ResolveIconPath(this.IsSpeakerMuted ? this.SpkIconPathOff : this.SpkIconPathOn)
tip := !this.IsSpeakerMuted ? T("tip.spkActive")
: this.SpkAll.Active ? T("tip.spkMutedAll") : T("tip.spkMuted")
this.SpkTray.Show(path, idx, tip)
}
; ---- Camera icon: opens the Windows Camera app and shows who is using a camera -------
static SetupCameraTray() {
if (this.CamTray = "")
this.CamTray := ExtraTrayIcon(4, () => MicController.OpenCameraApp(), this.BuildCameraMenu()
, (hwnd) => MicController.ShowDevicePicker("cam", hwnd))
this.UpdateCameraTrayIcon()
}
static BuildCameraMenu() {
camMenu := Menu()
camMenu.Add(this.M("menu.openCamera"), (*) => MicController.OpenCameraApp())
this.SafeMenuSetIcon(camMenu, this.M("menu.openCamera"), this.CamIconPath(true, false), 0)
camMenu.Add(this.M("menu.cameraPrivacy"), (*) => Run("ms-settings:privacy-webcam"))
this.SafeMenuSetIcon(camMenu, this.M("menu.cameraPrivacy"), "shell32.dll", 48)
camMenu.Add()
this.AddCommonMenuItems(camMenu)
return camMenu
}
; Grey = no app using a camera, violet = Windows Camera app open, green dot = in use.
static CamIconPath(appOpen, inUse) {
return A_ScriptDir "\icons\" this.IconTheme "\cam_" (appOpen ? "on" : "off") (inUse ? "_inuse" : "") ".ico"
}
static UpdateCameraTrayIcon() {
if (this.CamTray = "")
return
if !this.ShowTrayCam {
this.CamTray.Hide()
return
}
inUse := this.CamUsers.Length > 0
tip := inUse ? T("tip.camInUse", this.JoinNames(this.CamUsers))
: this.CamAppOpen ? T("tip.camAppOpen") : T("tip.camOff")
this.CamTray.Show(this.CamIconPath(this.CamAppOpen, inUse), 0, tip)
}
static OpenCameraApp() {
try {
Run("microsoft.windows.camera:")
} catch as e {
MicController.Notify(T("notify.cameraFailed", e.Message), this.AppName, "Icon!")
}
}
; Windows notifications can be turned off (Settings > System > Notifications); TrayTip is then
; silently dropped.
static ToastsEnabled() {
try return RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\PushNotifications", "ToastEnabled", 1) != 0
return true
}
; "HushDot is running" box above the clock, shown when HushDot is started by hand: there is no
; main window and new tray icons start hidden behind the ^ arrow. A window of its own, because
; Windows notifications may be off. Closes on OK, Esc or after 15 s, without taking the focus.
static ShowStartupNotice() {
if !this.ShowStartupBox
return
bg  := this.DarkMode ? "2B2B2B" : "FFFFFF"
fg  := this.DarkMode ? "FFFFFF" : "1A1A1A"
sub := this.DarkMode ? "C8C8C8" : "5E5E5E"
g := Gui("+AlwaysOnTop -Caption +ToolWindow +Border", this.AppName)
g.BackColor := bg
g.MarginX := 18, g.MarginY := 16
appIcon := A_IsCompiled ? A_ScriptFullPath : A_ScriptDir "\icons\app.ico"
try g.Add("Picture", "w32 h32 Icon1", appIcon)
g.SetFont("s11 bold c" fg, "Segoe UI")
g.Add("Text", "x+12 yp+6 w300", this.Ui(T("startup.title")))
g.SetFont("s9 norm c" sub, "Segoe UI")
g.Add("Text", "xm y+16 w344", this.Ui(T("startup.body")))
chk := g.Add("CheckBox", "xm y+14 w230 c" sub, this.Ui(T("startup.dontShow")))
btn := g.Add("Button", "x+14 yp-5 w100 h28 Default", this.Ui(T("common.ok")))
closed := false
CloseNotice(*) {
if closed
return
closed := true
if chk.Value {
this.ShowStartupBox := false
this.SaveSettings()
}
try g.Destroy()
}
btn.OnEvent("Click", CloseNotice)
g.OnEvent("Escape", CloseNotice)
g.OnEvent("Close", CloseNotice)
g.Show("Hide AutoSize")
g.GetPos(, , &w, &h)
MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 33, "Int*", 2, "Int", 4)  ; rounded corners (Windows 11)
g.Show("NoActivate x" (right - w - 12) " y" (bottom - h - 12))
SetTimer(CloseNotice, -15000)
}
; TrayTip goes through AutoHotkey's own tray icon (the microphone). When that icon is hidden,
; or Windows notifications are off, show the message as a tooltip near the mouse instead, so
; errors are never silent.
static Notify(text, title, options := "") {
if (this.ShowTrayMic && this.ToastsEnabled()) {
TrayTip(text, title, options)
return
}
ToolTip(title ": " text)
SetTimer(() => ToolTip(), -5000)
}
; ---- Which icons are shown in the system tray ----------------------------------------
static VisibleTrayIconCount() => this.ShowTrayMic + this.ShowTraySpk + this.ShowTrayCam
static SetTrayIconVisible(key, visible) {
switch key {
case "mic":
this.ShowTrayMic := visible
A_IconHidden := !visible
if visible
this.UpdateState()
case "spk":
this.ShowTraySpk := visible
this.UpdateSpeakerTrayIcon()
case "cam":
this.ShowTrayCam := visible
if visible {
this.SensorHelperRestarts := 0
this.StartSensorHelper()
try this.RefreshCamUsers()
} else {
this.StopSensorHelper()
}
this.UpdateCameraTrayIcon()
}
}
; Explorer restarted: it sends "TaskbarCreated" to every top-level window, so re-add our
; icons once, shortly after (AutoHotkey restores the microphone icon itself).
static OnTaskbarCreated() {
if !this.RecreateTrayTimer
this.RecreateTrayTimer := ObjBindMethod(this, "RecreateExtraTrayIcons")
SetTimer(this.RecreateTrayTimer, -1000)
}
static RecreateExtraTrayIcons() {
for t in [this.SpkTray, this.CamTray] {
if (t != "")
t.Recreate()
}
}
static OnExitHandler(*) {
try this.StopSensorHelper()
for t in [this.SpkTray, this.CamTray] {
if (t != "")
try t.Hide()
}
}
static OnExit() {
ExitApp()
}
static ResolveIconPath(path) {
if !path
return ""
path := StrReplace(path, "/", "\")
path := StrReplace(path, "{app}", A_ScriptDir)
if FileExist(A_ScriptDir "\" path)
return A_ScriptDir "\" path
if FileExist(path)
return path
if RegExMatch(path, "i)\\icons\\(.+)$", &m) {
candidate := A_ScriptDir "\icons\" m[1]
if FileExist(candidate)
return candidate
}
if RegExMatch(path, "i)\\?([^\\]+\.ico)$", &m) {
themeFolder := this.TaskbarUsesLightTheme() ? "light" : "dark"
candidate := A_ScriptDir "\icons\" themeFolder "\" m[1]
if FileExist(candidate)
return candidate
otherFolder := this.TaskbarUsesLightTheme() ? "dark" : "light"
candidateAlt := A_ScriptDir "\icons\" otherFolder "\" m[1]
if FileExist(candidateAlt)
return candidateAlt
}
if !InStr(path, "\") {
sysPath := A_WinDir "\System32\" path
if FileExist(sysPath)
return sysPath
wow64 := A_WinDir "\SysWOW64\" path
if FileExist(wow64)
return wow64
}
return path
}
static SafeMenuSetIcon(menuObj, itemName, path, idx) {
resolved := this.ResolveIconPath(path)
try menuObj.SetIcon(itemName, resolved, idx)
}
static UpdateTrayMenuIcons() {
micPath := this.IsMuted ? this.IconPathMuted : this.IconPathUnmuted
micIdx  := this.IsMuted ? this.IconIdxMuted  : this.IconIdxUnmuted
this.SafeMenuSetIcon(A_TrayMenu, this.M("menu.toggleMic"), micPath, micIdx)
spkPath := this.IsSpeakerMuted ? this.SpkIconPathOff : this.SpkIconPathOn
spkIdx  := this.IsSpeakerMuted ? this.SpkIconIdxOff  : this.SpkIconIdxOn
this.SafeMenuSetIcon(A_TrayMenu, this.M("menu.toggleSpk"), spkPath, spkIdx)
}
static UpdateState() {
micTarget := this.CurrentMicId != "" ? this.CurrentMicId : this.CurrentMicName
spkTarget := this.CurrentSpeakerId != "" ? this.CurrentSpeakerId : this.CurrentSpeakerName
gotMic := false
gotSpk := false
this.SyncAllGroups()
if (this.MuteAllMics || this.MicAll.Active) {
try {
allMuted := this.AllInGroupMuted(this.MicAll)
if (allMuted != -1) {
this.IsMuted := allMuted = 1
gotMic := true
}
}
}
; While "mute all" is not engaged the speaker icon follows the selected output (read below).
if (this.SpkAll.Active || (this.MuteAllSpeakers && !this.SpkFollowsSelected)) {
try {
allMuted := this.AllInGroupMuted(this.SpkAll)
if (allMuted != -1) {
this.IsSpeakerMuted := allMuted = 1
gotSpk := true
}
}
}
loop 3 {
if (!gotMic && micTarget != "") {
try {
this.IsMuted := SoundGetMute(, micTarget)
gotMic := true
}
}
if (!gotSpk && spkTarget != "") {
try {
this.IsSpeakerMuted := SoundGetMute(, spkTarget)
gotSpk := true
}
}
if ((gotMic || micTarget = "") && (gotSpk || spkTarget = ""))
break
if (A_Index < 3)
Sleep(50)
}
if ((!gotMic && micTarget != "") || (!gotSpk && spkTarget != "")) {
SetTimer(() => MicController.AutoRefreshDevices(), -200)
}
this.DeviceCheckCounter++
if (this.DeviceCheckCounter >= 5) {
this.DeviceCheckCounter := 0
micValid := this.CurrentMicName != "" && this.AvailableMics.Has(this.CurrentMicName)
spkValid := this.CurrentSpeakerName != "" && this.AvailableSpeakers.Has(this.CurrentSpeakerName)
if (!micValid || !spkValid)
this.AutoRefreshDevices()
}
if this.IsMuted {
resolvedPath := this.ResolveIconPath(this.IconPathMuted)
iconIdx := this.IconIdxMuted
tip := (this.MuteAllMics || this.MicAll.Active) ? T("tip.micMutedAll") : T("tip.micMuted")
} else {
resolvedPath := this.ResolveIconPath(this.IconPathUnmuted)
iconIdx := this.IconIdxUnmuted
tip := T("tip.micActive")
}
; Orange dot when any app is using a microphone, muted or not (like the iPhone indicator).
if (this.MicUsers.Length > 0) {
inUsePath := this.InUseIconPath(resolvedPath)
if (inUsePath != "")
resolvedPath := inUsePath
tip .= "`n" T("tip.inUseBy", this.JoinNames(this.MicUsers))
}
if this.ShowTrayMic {
try TraySetIcon(resolvedPath, iconIdx)
A_IconTip := StrLen(tip) > 127 ? SubStr(tip, 1, 124) "..." : tip
}
this.LastMicMuteState := this.IsMuted
this.UpdateTrayMenuIcons()
this.UpdateSpeakerTrayIcon()
this.UpdateCameraTrayIcon()
this.UpdateGui()
this.UpdateMiniWindow()
}
static ShowGUI() {
if (this.MainGui != "") {
this.MainGui.Show()
return
}
bg   := "F3F3F3"
card := "FFFFFF"
fg   := "1A1A1A"
sub  := "616161"
L(key) => MicController.Ui(T(key))
g := Gui("+AlwaysOnTop -MinimizeBox", this.AppName)
g.BackColor := bg
g.MarginX := 16
g.MarginY := 12
g.SetFont("s10", "Segoe UI")
this.MainGui := g
g.SetFont("s14 bold", "Segoe UI")
hdr := g.Add("Text", "xm w368 center", this.AppName)
hdr.Opt("c" fg)
g.SetFont("s8", "Segoe UI")
ver := g.Add("Text", "xm w368 center", L("controls.subtitle"))
ver.Opt("c" sub)
g.SetFont("s10", "Segoe UI")
g.Add("Text", "xm y+8 w368 h1 0x10")
g.SetFont("s9 bold", "Segoe UI")
g.Add("Text", "xm y+10 w368 h28 0x200 Background" card, "   " L("controls.mic")).Opt("c" fg)
g.SetFont("s9 norm", "Segoe UI")
micList := this.DeviceList(this.AvailableMics, this.CurrentMicName, this.CurrentMicId, "device.noMic", &selMicIdx)
this.DropdownMics := g.Add("DropDownList", "xm y+4 w368 Choose" selMicIdx, micList)
this.DropdownMics.Opt("Background" card " c" fg)
this.DropdownMics.OnEvent("Change", (*) => this.SelectMic(this.DropdownMics.Text))
g.SetFont("s16 bold", "Segoe UI")
this.TextMicStatus := g.Add("Text", "xm y+6 w368 h40 center Background" card, L("controls.checking"))
this.TextMicStatus.Opt("c" sub)
g.SetFont("s10", "Segoe UI")
this.BtnHushDot := g.Add("Button", "xm y+4 w368 h38", L("controls.toggleMic"))
this.BtnHushDot.OnEvent("Click", (*) => this.ToggleMicMute())
g.Add("Text", "xm y+12 w368 h1 0x10")
g.SetFont("s9 bold", "Segoe UI")
g.Add("Text", "xm y+10 w368 h28 0x200 Background" card, "   " L("controls.spk")).Opt("c" fg)
g.SetFont("s9 norm", "Segoe UI")
spkList := this.DeviceList(this.AvailableSpeakers, this.CurrentSpeakerName, this.CurrentSpeakerId, "device.noSpk", &selSpkIdx)
this.DropdownSpks := g.Add("DropDownList", "xm y+4 w368 Choose" selSpkIdx, spkList)
this.DropdownSpks.Opt("Background" card " c" fg)
this.DropdownSpks.OnEvent("Change", (*) => this.SelectSpeaker(this.DropdownSpks.Text))
g.SetFont("s16 bold", "Segoe UI")
this.TextSpkStatus := g.Add("Text", "xm y+6 w368 h40 center Background" card, L("controls.checking"))
this.TextSpkStatus.Opt("c" sub)
g.SetFont("s10", "Segoe UI")
this.BtnSpkToggle := g.Add("Button", "xm y+4 w368 h38", L("controls.toggleSpk"))
this.BtnSpkToggle.OnEvent("Click", (*) => this.ToggleSpeakerMute())
g.Add("Text", "xm y+12 w368 h1 0x10")
btnSettings := g.Add("Button", "xm y+8 w178 h34", L("controls.settings"))
btnSettings.OnEvent("Click", (*) => this.ShowSettings())
btnWinSound := g.Add("Button", "x+12 yp w178 h34", L("controls.soundSettings"))
btnWinSound.OnEvent("Click", (*) => Run("ms-settings:sound"))
g.OnEvent("Close", (*) => (this.MainGui := "", g.Destroy()))
g.Show("w400 AutoSize")
this.UpdateGui()
}
; Picking a device anywhere (Settings, Show Controls or the Ctrl+right-click menu) goes
; through these two, so every open window shows the same choice.
static SelectMic(name) {
if !this.AvailableMics.Has(name)
return
this.CurrentMicName := name
this.CurrentMicId   := this.AvailableMics[name]
this.ApplyMicChoice(name)
this.SaveSettings()
this.UpdateState()
this.SyncDeviceControls()
this.NotifySettingsSaved()
}
static SelectSpeaker(name) {
if !this.AvailableSpeakers.Has(name)
return
this.CurrentSpeakerName := name
this.CurrentSpeakerId   := this.AvailableSpeakers[name]
this.ApplySpeakerChoice(name)
this.SaveSettings()
this.UpdateState()
this.SyncDeviceControls()
this.NotifySettingsSaved()
}
static SyncDeviceControls() {
if (this.SettingsGui != "") {
this.ChooseByText(this.SettingsDdMic, this.CurrentMicName)
this.ChooseByText(this.SettingsDdSpk, this.CurrentSpeakerName)
try this.SettingsLblMicStatus.Value := this.Ui(T("device.active", this.GetMicDisplayName()))
try this.SettingsLblSpkStatus.Value := this.Ui(T("device.active", this.GetSpkDisplayName()))
}
if (this.MainGui != "") {
this.ChooseByText(this.DropdownMics, this.CurrentMicName)
this.ChooseByText(this.DropdownSpks, this.CurrentSpeakerName)
}
}
; Selects the item with exactly this text (Choose(text) would also match a longer name).
static ChooseByText(ctrl, text) {
if (ctrl = "" || text = "")
return
try {
for i, item in ControlGetItems(ctrl) {
if (item = text) {
if (ctrl.Value != i)
ctrl.Choose(i)
return
}
}
}
}
static UpdateGui() {
if (this.MainGui = "")
return
card := this.ThemeCard
try {
if this.IsMuted {
this.TextMicStatus.Value := "  " T("controls.micMuted")
this.TextMicStatus.Opt("cE81123 Background" card)
this.BtnHushDot.Text := this.Ui(T("controls.unmuteMic"))
} else {
this.TextMicStatus.Value := "  " T("controls.micLive")
this.TextMicStatus.Opt("c0F7B0F Background" card)
this.BtnHushDot.Text := this.Ui(T("controls.muteMic"))
}
}
try {
if this.IsSpeakerMuted {
this.TextSpkStatus.Value := "  " T("controls.spkMuted")
this.TextSpkStatus.Opt("cE81123 Background" card)
this.BtnSpkToggle.Text := this.Ui(T("controls.unmuteSpk"))
} else {
this.TextSpkStatus.Value := "  " T("controls.spkActive")
this.TextSpkStatus.Opt("c0F7B0F Background" card)
this.BtnSpkToggle.Text := this.Ui(T("controls.muteSpk"))
}
}
}
static ShowMiniWindow() {
if (this.MiniGui != "")
return
if !(this.ShowMiniMicIcon || this.ShowMiniSpkIcon) {
this.ShowMiniMicIcon := true
this.ShowMiniSpkIcon := true
}
this.ApplyTheme()
bg := this.ThemeCard
borderStyle := this.MiniWindowBorder ? " +Border" : ""
borderExtra := this.MiniWindowBorder ? 2 : 0
dpiScale := A_ScreenDPI / 96.0
sizeScale := Max(0.01, Min(2.0, this.MiniWindowSize / 100.0)) * dpiScale
btnSize := Max(24, Round(32 * sizeScale))
iconSize := Max(16, Round(24 * sizeScale))
margin := Max(4, Round(6 * sizeScale))
if Mod(btnSize, 2) != 0
btnSize++
if Mod(iconSize, 2) != 0
iconSize++
visibleCount := 0
if (this.ShowMiniMicIcon)
visibleCount++
if (this.ShowMiniSpkIcon)
visibleCount++
windowW := margin + (btnSize * visibleCount) + (margin * (visibleCount - 1)) + margin
windowH := margin + btnSize + margin
m := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x08000000" borderStyle, "HushDotMini")
m.BackColor := bg
this.MiniGui := m
this.MiniMenu := Menu()
currX := margin
btnRadius := Max(4, Round(8 * sizeScale))
if (this.ShowMiniMicIcon) {
bgCtrl := m.Add("Text", "x" currX " y" margin " w" btnSize " h" btnSize " Background" bg, "")
bgCtrl.OnEvent("Click", (*) => this.ToggleMicMute())
bgCtrl.OnEvent("ContextMenu", (*) => this.MiniMenu.Show())
this.MiniMicBgCtrl := bgCtrl
iconPad := (btnSize - iconSize) // 2
iconX := currX + iconPad
iconY := margin + iconPad
iconPath := this.IsMuted ? this.IconPathMuted : this.IconPathUnmuted
iconIndex := this.IsMuted ? this.IconIdxMuted : this.IconIdxUnmuted
resolvedPath := this.ResolveIconPath(iconPath)
picCtrl := m.Add("Picture", "x" iconX " y" iconY " w" iconSize " h" iconSize " Icon" (iconIndex + 1) " BackgroundTrans", resolvedPath)
picCtrl.OnEvent("Click", (*) => this.ToggleMicMute())
picCtrl.OnEvent("ContextMenu", (*) => this.MiniMenu.Show())
this.MiniMicIconCtrl := picCtrl
this.ApplyMiniWindowRounding(bgCtrl.Hwnd, btnSize, btnSize, btnRadius)
currX += btnSize + margin
} else {
this.MiniMicIconCtrl := ""
this.MiniMicBgCtrl := ""
}
if (this.ShowMiniSpkIcon) {
bgCtrl := m.Add("Text", "x" currX " y" margin " w" btnSize " h" btnSize " Background" bg, "")
bgCtrl.OnEvent("Click", (*) => this.ToggleSpeakerMute())
bgCtrl.OnEvent("ContextMenu", (*) => this.MiniMenu.Show())
this.MiniSpkBgCtrl := bgCtrl
iconPad := (btnSize - iconSize) // 2
iconX := currX + iconPad
iconY := margin + iconPad
iconPath := this.IsSpeakerMuted ? this.SpkIconPathOff : this.SpkIconPathOn
iconIndex := this.IsSpeakerMuted ? this.SpkIconIdxOff : this.SpkIconIdxOn
resolvedPath := this.ResolveIconPath(iconPath)
picCtrl := m.Add("Picture", "x" iconX " y" iconY " w" iconSize " h" iconSize " Icon" (iconIndex + 1) " BackgroundTrans", resolvedPath)
picCtrl.OnEvent("Click", (*) => this.ToggleSpeakerMute())
picCtrl.OnEvent("ContextMenu", (*) => this.MiniMenu.Show())
this.MiniSpkIconCtrl := picCtrl
this.ApplyMiniWindowRounding(bgCtrl.Hwnd, btnSize, btnSize, btnRadius)
} else {
this.MiniSpkIconCtrl := ""
this.MiniSpkBgCtrl := ""
}
this.MiniMenu.Add(this.M("menu.closeMini"), (*) => this.DestroyMiniWindow())
m.OnEvent("ContextMenu", (*) => this.MiniMenu.Show())
m.OnEvent("Close", (*) => (this.MiniGui := ""))
showOpts := "w" windowW " h" windowH " NoActivate"
if (this.MiniWindowSavedX && this.MiniWindowSavedY) {
showOpts := "x" this.MiniWindowSavedX " y" this.MiniWindowSavedY " " showOpts
} else if (this.MiniWindowCenterX && this.MiniWindowCenterY) {
showOpts := "x" Round(this.MiniWindowCenterX - windowW / 2) " y" Round(this.MiniWindowCenterY - windowH / 2) " " showOpts
}
m.Show(showOpts)
this.ApplyMiniWindowRounding(m.Hwnd, windowW, windowH, Max(8, Round(12 * sizeScale)))
this.MiniLButtonDownHandler := ObjBindMethod(this, "OnMiniLButtonDown")
this.MiniCursorHandler  := ObjBindMethod(this, "OnMiniCursorMessage")
this.MiniMoveHandler    := ObjBindMethod(this, "OnMiniMove")
this.MiniMouseMoveHandler := ObjBindMethod(this, "OnMiniMouseMove")
this.MiniHoverTimerActive := false
this.OnMiniMouseMoveAction := ObjBindMethod(this, "CheckMiniHover")
OnMessage(0x0200, this.MiniMouseMoveHandler)
OnMessage(0x0201, this.MiniLButtonDownHandler)
OnMessage(0x20, this.MiniCursorHandler)
OnMessage(0x3,  this.MiniMoveHandler)
this.UpdateMiniWindow()
}
static ApplyMiniWindowRounding(hwnd, width, height, radius := 12) {
if (!hwnd)
return
hrgn := DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", width + 1, "Int", height + 1, "Int", radius, "Int", radius, "Ptr")
if (hrgn)
DllCall("SetWindowRgn", "Ptr", hwnd, "Ptr", hrgn, "Int", true)
}
static BeginMiniDrag() {
if (this.MiniGui = "")
return
DllCall("User32.dll\ReleaseCapture")
DllCall("User32.dll\SendMessageW", "Ptr", this.MiniGui.Hwnd, "UInt", 0x112, "Ptr", 0xF012, "Ptr", 0)
}
static SetMiniCursor(cursorId) {
cursor := DllCall("LoadCursor", "Ptr", 0, "UInt", cursorId, "Ptr")
if cursor
DllCall("SetCursor", "Ptr", cursor)
}
static OnMiniLButtonDown(wParam, lParam, msg, hwnd) {
if (!this.MiniGui)
return
if (hwnd = this.MiniGui.Hwnd) {
DllCall("ReleaseCapture")
DllCall("PostMessage", "Ptr", hwnd, "UInt", 0xA1, "Ptr", 2, "Ptr", 0)
}
}
static OnMiniCursorMessage(wParam, lParam, msg, hwnd) {
if (hwnd = this.MiniGui.Hwnd || DllCall("GetParent", "Ptr", hwnd, "Ptr") = this.MiniGui.Hwnd) {
cursor := DllCall("LoadCursor", "Ptr", 0, "UInt", 32649, "Ptr")
if cursor {
DllCall("SetCursor", "Ptr", cursor)
return true
}
}
return false
}
static OnMiniMove(wParam, lParam, msg, hwnd) {
if (hwnd = this.MiniGui.Hwnd) {
this.MiniWindowSavedX := lParam & 0xFFFF
this.MiniWindowSavedY := lParam >> 16
this.SaveSettings()
}
}
static OnMiniMouseMove(wParam, lParam, msg, hwnd) {
if (!this.MiniGui)
return
if (!this.MiniHoverTimerActive && (hwnd = this.MiniGui.Hwnd || DllCall("GetParent", "Ptr", hwnd, "Ptr") = this.MiniGui.Hwnd)) {
this.MiniHoverTimerActive := true
SetTimer(this.OnMiniMouseMoveAction, 25)
}
}
static CurrentHoverState := ""
static CheckMiniHover() {
if (!this.MiniGui) {
this.MiniHoverTimerActive := false
this.CurrentHoverState := ""
SetTimer(this.OnMiniMouseMoveAction, 0)
return
}
try {
MouseGetPos(,, &mWin, &mCtrl)
if (mWin != this.MiniGui.Hwnd) {
this.UpdateHoverState("")
this.MiniHoverTimerActive := false
SetTimer(this.OnMiniMouseMoveAction, 0)
return
}
if (HasProp(this, "MiniMicIconCtrl") && this.MiniMicIconCtrl && (mCtrl = this.MiniMicIconCtrl.Hwnd || mCtrl = this.MiniMicBgCtrl.Hwnd)) {
this.UpdateHoverState("Mic")
} else if (HasProp(this, "MiniSpkIconCtrl") && this.MiniSpkIconCtrl && (mCtrl = this.MiniSpkIconCtrl.Hwnd || mCtrl = this.MiniSpkBgCtrl.Hwnd)) {
this.UpdateHoverState("Spk")
} else {
this.UpdateHoverState("")
}
} catch {
this.UpdateHoverState("")
this.MiniHoverTimerActive := false
SetTimer(this.OnMiniMouseMoveAction, 0)
}
}
static UpdateHoverState(state) {
if (this.CurrentHoverState == state)
return
this.CurrentHoverState := state
if (HasProp(this, "MiniMicBgCtrl") && this.MiniMicBgCtrl)
this.MiniMicBgCtrl.Opt("Background" (state == "Mic" ? this.ThemeHover : this.ThemeCard))
if (HasProp(this, "MiniSpkBgCtrl") && this.MiniSpkBgCtrl)
this.MiniSpkBgCtrl.Opt("Background" (state == "Spk" ? this.ThemeHover : this.ThemeCard))
}
static DestroyMiniWindow() {
if (this.MiniGui != "") {
try {
rect := Buffer(16, 0)
if DllCall("GetWindowRect", "Ptr", this.MiniGui.Hwnd, "Ptr", rect)
{
left := NumGet(rect, 0, "Int")
top := NumGet(rect, 4, "Int")
right := NumGet(rect, 8, "Int")
bottom := NumGet(rect, 12, "Int")
this.MiniWindowCenterX := Round((left + right) / 2)
this.MiniWindowCenterY := Round((top + bottom) / 2)
this.MiniWindowSavedX := left
this.MiniWindowSavedY := top
this.SaveSettings()
}
} catch {
this.MiniWindowCenterX := ""
this.MiniWindowCenterY := ""
this.MiniWindowSavedX := ""
this.MiniWindowSavedY := ""
}
if HasProp(this, "MiniLButtonDownHandler") && this.MiniLButtonDownHandler
OnMessage(0x0201, this.MiniLButtonDownHandler, 0)
if this.MiniCursorHandler
OnMessage(0x20, this.MiniCursorHandler, 0)
if this.MiniMoveHandler
OnMessage(0x3, this.MiniMoveHandler, 0)
if HasProp(this, "MiniMouseMoveHandler") && this.MiniMouseMoveHandler
OnMessage(0x0200, this.MiniMouseMoveHandler, 0)
if HasProp(this, "OnMiniMouseMoveAction") && this.OnMiniMouseMoveAction
try SetTimer(this.OnMiniMouseMoveAction, 0)
this.MiniGui.Destroy()
this.MiniGui := ""
this.MiniMicIconCtrl := ""
this.MiniMicBgCtrl := ""
this.MiniSpkIconCtrl := ""
this.MiniSpkBgCtrl := ""
this.MiniMenu := ""
this.MiniLButtonDownHandler := ""
this.MiniCursorHandler := ""
this.MiniMoveHandler := ""
this.MiniMouseMoveHandler := ""
this.OnMiniMouseMoveAction := ""
}
}
static UpdateMiniWindow() {
if (this.MiniGui = "")
return
bg := this.ThemeCard
this.MiniGui.BackColor := bg
try {
if (HasProp(this, "MiniMicIconCtrl") && this.ShowMiniMicIcon && this.MiniMicIconCtrl) {
iconIndex := this.IsMuted ? this.IconIdxMuted : this.IconIdxUnmuted
iconPath := this.IsMuted ? this.IconPathMuted : this.IconPathUnmuted
resolvedPath := this.ResolveIconPath(iconPath)
this.MiniMicIconCtrl.Opt("Icon" (iconIndex + 1))
this.MiniMicIconCtrl.Value := resolvedPath
}
}
try {
if (HasProp(this, "MiniSpkIconCtrl") && this.ShowMiniSpkIcon && this.MiniSpkIconCtrl) {
iconIndex := this.IsSpeakerMuted ? this.SpkIconIdxOff : this.SpkIconIdxOn
iconPath := this.IsSpeakerMuted ? this.SpkIconPathOff : this.SpkIconPathOn
resolvedPath := this.ResolveIconPath(iconPath)
this.MiniSpkIconCtrl.Opt("Icon" (iconIndex + 1))
this.MiniSpkIconCtrl.Value := resolvedPath
}
}
}
static ShowSettings(startPage := 1) {
if (this.SettingsGui != "") {
this.SettingsGui.Show()
return
}
L(key, args*) => MicController.Ui(T(key, args*))
Group(key) => "  " L(key) "  "
g := Gui("-MinimizeBox -MaximizeBox", T("settings.title", this.AppName))
g.BackColor := "FBFBFB"
this.SettingsGui := g
sidebarW := 210
g.Add("Text", "x0 y0 w" sidebarW " h590 BackgroundF2F4F7")
g.SetFont("s12 bold", "Segoe UI")
g.Add("Text", "x20 y18 w170 c1A1A1A BackgroundTrans", this.AppName)
g.SetFont("s8", "Segoe UI")
g.Add("Text", "x20 y40 w170 c707070 BackgroundTrans", L("settings.tagline", this.Version))
g.Add("Text", "x16 y62 w178 h1 0x10 BackgroundTrans")
pages := [[], [], [], [], []]
g.SetFont("s14 bold", "Segoe UI")
pages[1].Push(g.Add("Text", "x240 y18 w560 c1A1A1A", L("audio.title")))
g.SetFont("s9", "Segoe UI")
pages[1].Push(g.Add("Text", "x240 y44 w560 c5E5E5E", L("audio.subtitle")))
pages[1].Push(g.Add("GroupBox", "x240 y75 w560 h190", Group("audio.micGroup")))
; With "Mute all microphones" on, every microphone is muted and this choice is only the
; fallback, so the label says so.
lblMicPick := g.Add("Text", "x256 y100 w528 c1A1A1A", this.MicPickLabel())
pages[1].Push(lblMicPick)
this.SettingsLblMicPick := lblMicPick
micList := this.DeviceList(this.AvailableMics, this.CurrentMicName, this.CurrentMicId, "device.noMic", &selMicIdx)
ddMic := g.Add("DropDownList", "x256 y122 w424 Choose" selMicIdx, micList)
pages[1].Push(ddMic)
this.SettingsDdMic := ddMic
ddMic.OnEvent("Change", (*) => this.SelectMic(ddMic.Text))
btnRefMic := g.Add("Button", "x688 y121 w96 h28", "🔄 " L("audio.refresh"))
btnRefMic.OnEvent("Click", (*) => this.OnRefreshMics())
pages[1].Push(btnRefMic)
lblMicStatus := g.Add("Text", "x256 y156 w528 c5E5E5E", L("device.active", this.GetMicDisplayName()))
pages[1].Push(lblMicStatus)
this.SettingsLblMicStatus := lblMicStatus
btnWinRec := g.Add("Button", "x256 y185 w220 h30", "🎙️ " L("audio.soundRecording"))
btnWinRec.OnEvent("Click", (*) => Run("rundll32.exe shell32.dll,Control_RunDLL mmsys.cpl,,1"))
pages[1].Push(btnWinRec)
btnWinMicPriv := g.Add("Button", "x486 y185 w220 h30", "🔒 " L("audio.micPrivacy"))
btnWinMicPriv.OnEvent("Click", (*) => Run("ms-settings:privacy-microphone"))
pages[1].Push(btnWinMicPriv)
chkMuteAll := g.Add("CheckBox", "x256 y228 w528 c1A1A1A", L("audio.muteAllMics"))
chkMuteAll.Value := this.MuteAllMics ? 1 : 0
pages[1].Push(chkMuteAll)
OnInstantMuteAllToggle() {
this.MuteAllMics := chkMuteAll.Value = 1
try lblMicPick.Value := this.MicPickLabel()
this.SaveSettings()
this.UpdateState()
this.NotifySettingsSaved()
}
chkMuteAll.OnEvent("Click", (*) => OnInstantMuteAllToggle())
pages[1].Push(g.Add("GroupBox", "x240 y280 w560 h190", Group("audio.spkGroup")))
pages[1].Push(g.Add("Text", "x256 y305 w528 c1A1A1A", L("audio.spkLabel")))
spkList := this.DeviceList(this.AvailableSpeakers, this.CurrentSpeakerName, this.CurrentSpeakerId, "device.noSpk", &selSpkIdx)
ddSpk := g.Add("DropDownList", "x256 y327 w424 Choose" selSpkIdx, spkList)
pages[1].Push(ddSpk)
this.SettingsDdSpk := ddSpk
ddSpk.OnEvent("Change", (*) => this.SelectSpeaker(ddSpk.Text))
btnRefSpk := g.Add("Button", "x688 y326 w96 h28", "🔄 " L("audio.refresh"))
btnRefSpk.OnEvent("Click", (*) => this.OnRefreshSpeakers())
pages[1].Push(btnRefSpk)
lblSpkStatus := g.Add("Text", "x256 y361 w528 c5E5E5E", L("device.active", this.GetSpkDisplayName()))
pages[1].Push(lblSpkStatus)
this.SettingsLblSpkStatus := lblSpkStatus
btnWinPlay := g.Add("Button", "x256 y390 w220 h30", "🔊 " L("audio.playback"))
btnWinPlay.OnEvent("Click", (*) => Run("rundll32.exe shell32.dll,Control_RunDLL mmsys.cpl,,0"))
pages[1].Push(btnWinPlay)
btnWinSound := g.Add("Button", "x486 y390 w220 h30", "⚙️ " L("audio.soundSettings"))
btnWinSound.OnEvent("Click", (*) => Run("ms-settings:sound"))
pages[1].Push(btnWinSound)
chkMuteAllSpk := g.Add("CheckBox", "x256 y433 w528 c1A1A1A", L("audio.muteAllSpks"))
chkMuteAllSpk.Value := this.MuteAllSpeakers ? 1 : 0
pages[1].Push(chkMuteAllSpk)
OnInstantMuteAllSpkToggle() {
this.MuteAllSpeakers := chkMuteAllSpk.Value = 1
this.SaveSettings()
this.UpdateState()
this.NotifySettingsSaved()
}
chkMuteAllSpk.OnEvent("Click", (*) => OnInstantMuteAllSpkToggle())
pages[1].Push(g.Add("Text", "x240 y482 w560 c5E5E5E", "💡 " L("audio.ctrlTip")))
shortcutOptions := [
"Ctrl+Shift+M",
"Ctrl+Shift+S",
"Ctrl+Alt+M",
"Ctrl+Alt+S",
"Win+Alt+M",
"Win+Alt+S",
"F1",
"F2",
"F3",
"F4",
"F5",
"F6",
"F7",
"F8",
"F9",
"F10",
"F11",
"F12",
"Pause",
"ScrollLock"
]
shortcutKeys := [
"^+m",
"^+s",
"^!m",
"^!s",
"#!m",
"#!s",
"F1",
"F2",
"F3",
"F4",
"F5",
"F6",
"F7",
"F8",
"F9",
"F10",
"F11",
"F12",
"Pause",
"ScrollLock"
]
FindKeyIdx(key) {
clean := MicController.CleanShortcutKey(key)
loop shortcutKeys.Length {
if (StrCompare(shortcutKeys[A_Index], clean, 1) = 0 || StrCompare(shortcutOptions[A_Index], clean, 1) = 0)
return A_Index
}
return 1
}
g.SetFont("s14 bold", "Segoe UI")
pages[2].Push(g.Add("Text", "x240 y18 w560 c1A1A1A", L("shortcuts.title")))
g.SetFont("s9", "Segoe UI")
pages[2].Push(g.Add("Text", "x240 y44 w560 c5E5E5E", L("shortcuts.subtitle")))
pages[2].Push(g.Add("GroupBox", "x240 y75 w560 h190", Group("shortcuts.group")))
pages[2].Push(g.Add("Text", "x256 y100 w528 c1A1A1A", L("shortcuts.micKey")))
ddMicKey := g.Add("DropDownList", "x256 y122 w260 Choose" FindKeyIdx(this.MicShortcutKey), shortcutOptions)
pages[2].Push(ddMicKey)
pages[2].Push(g.Add("Text", "x256 y165 w528 c1A1A1A", L("shortcuts.spkKey")))
ddSpkKey := g.Add("DropDownList", "x256 y187 w260 Choose" FindKeyIdx(this.SpkShortcutKey), shortcutOptions)
pages[2].Push(ddSpkKey)
OnInstantShortcutChange() {
newMicKey := shortcutKeys[ddMicKey.Value]
newSpkKey := shortcutKeys[ddSpkKey.Value]
if (newMicKey = newSpkKey && newMicKey != "") {
MsgBox(T("shortcuts.same"), this.AppName, "Icon! 0x30")
ddMicKey.Choose(FindKeyIdx(this.MicShortcutKey))
ddSpkKey.Choose(FindKeyIdx(this.SpkShortcutKey))
return
}
this.ReRegisterHotkeys(newMicKey, newSpkKey)
this.SaveSettings()
this.NotifySettingsSaved()
}
ddMicKey.OnEvent("Change", (*) => OnInstantShortcutChange())
ddSpkKey.OnEvent("Change", (*) => OnInstantShortcutChange())
pages[2].Push(g.Add("Text", "x256 y230 w528 c5E5E5E", "ℹ️ " L("shortcuts.info")))
pages[2].Push(g.Add("GroupBox", "x240 y280 w560 h190", Group("shortcuts.winGroup")))
btnRec2 := g.Add("Button", "x256 y315 w250 h32", "🎙️ " L("shortcuts.recording"))
btnRec2.OnEvent("Click", (*) => Run("rundll32.exe shell32.dll,Control_RunDLL mmsys.cpl,,1"))
pages[2].Push(btnRec2)
btnPlay2 := g.Add("Button", "x516 y315 w250 h32", "🔊 " L("shortcuts.playback"))
btnPlay2.OnEvent("Click", (*) => Run("rundll32.exe shell32.dll,Control_RunDLL mmsys.cpl,,0"))
pages[2].Push(btnPlay2)
btnPriv2 := g.Add("Button", "x256 y365 w250 h32", "🔒 " L("shortcuts.micPrivacy"))
btnPriv2.OnEvent("Click", (*) => Run("ms-settings:privacy-microphone"))
pages[2].Push(btnPriv2)
btnSnd2 := g.Add("Button", "x516 y365 w250 h32", "⚙️ " L("shortcuts.sound"))
btnSnd2.OnEvent("Click", (*) => Run("ms-settings:sound"))
pages[2].Push(btnSnd2)
g.SetFont("s14 bold", "Segoe UI")
pages[3].Push(g.Add("Text", "x240 y18 w560 c1A1A1A", L("mini.title")))
g.SetFont("s9", "Segoe UI")
pages[3].Push(g.Add("Text", "x240 y44 w560 c5E5E5E", L("mini.subtitle")))
pages[3].Push(g.Add("GroupBox", "x240 y75 w560 h395", Group("mini.group")))
chkMini := g.Add("CheckBox", "x256 y105 w520 c1A1A1A", L("mini.enable"))
chkMini.Value := this.EnableMiniWindow ? 1 : 0
pages[3].Push(chkMini)
OnInstantMiniToggle() {
this.EnableMiniWindow := chkMini.Value = 1
if this.EnableMiniWindow {
if (this.MiniGui != "")
this.DestroyMiniWindow()
this.ShowMiniWindow()
} else {
this.DestroyMiniWindow()
}
this.SaveSettings()
this.NotifySettingsSaved()
}
chkMini.OnEvent("Click", (*) => OnInstantMiniToggle())
chkDark := g.Add("CheckBox", "x256 y140 w520 c1A1A1A", L("mini.dark"))
chkDark.Value := this.DarkMode ? 1 : 0
pages[3].Push(chkDark)
OnInstantDarkToggle() {
this.DarkMode := chkDark.Value = 1
this.ApplyTheme()
if (this.MiniGui != "") {
this.DestroyMiniWindow()
this.ShowMiniWindow()
}
this.SaveSettings()
this.UpdateTrayMenuIcons()
this.UpdateSpeakerTrayIcon()
this.NotifySettingsSaved()
}
chkDark.OnEvent("Click", (*) => OnInstantDarkToggle())
chkBorder := g.Add("CheckBox", "x256 y175 w520 c1A1A1A", L("mini.border"))
chkBorder.Value := this.MiniWindowBorder ? 1 : 0
pages[3].Push(chkBorder)
OnInstantBorderToggle() {
this.MiniWindowBorder := chkBorder.Value = 1
if (this.MiniGui != "") {
this.DestroyMiniWindow()
this.ShowMiniWindow()
}
this.SaveSettings()
this.NotifySettingsSaved()
}
chkBorder.OnEvent("Click", (*) => OnInstantBorderToggle())
chkShowMic := g.Add("CheckBox", "x256 y210 w520 c1A1A1A", L("mini.showMic"))
chkShowMic.Value := this.ShowMiniMicIcon ? 1 : 0
pages[3].Push(chkShowMic)
chkShowSpk := g.Add("CheckBox", "x256 y245 w520 c1A1A1A", L("mini.showSpk"))
chkShowSpk.Value := this.ShowMiniSpkIcon ? 1 : 0
pages[3].Push(chkShowSpk)
OnInstantMiniIconToggle() {
if (chkShowMic.Value = 0 && chkShowSpk.Value = 0) {
chkShowMic.Value := 1
MsgBox(T("mini.oneIcon"), this.AppName, "Icon! 0x30")
}
this.ShowMiniMicIcon := chkShowMic.Value = 1
this.ShowMiniSpkIcon := chkShowSpk.Value = 1
if (this.MiniGui != "") {
this.DestroyMiniWindow()
this.ShowMiniWindow()
}
this.SaveSettings()
this.NotifySettingsSaved()
}
chkShowMic.OnEvent("Click", (*) => OnInstantMiniIconToggle())
chkShowSpk.OnEvent("Click", (*) => OnInstantMiniIconToggle())
pages[3].Push(g.Add("Text", "x256 y285 w300 c1A1A1A", L("mini.size")))
sldMiniSize := g.Add("Slider", "x256 y305 w300 Range1-200", this.MiniWindowSize)
pages[3].Push(sldMiniSize)
lblSize := g.Add("Text", "x570 y305 w60 c1A1A1A", this.MiniWindowSize "%")
pages[3].Push(lblSize)
OnInstantSizeChange() {
lblSize.Value := sldMiniSize.Value "%"
this.MiniWindowSize := sldMiniSize.Value
SetTimer(() => OnApplySizeChange(), -150)
}
OnApplySizeChange() {
if (this.MiniGui != "") {
this.DestroyMiniWindow()
this.ShowMiniWindow()
}
this.SaveSettings()
this.NotifySettingsSaved()
}
sldMiniSize.OnEvent("Change", (*) => OnInstantSizeChange())
pages[3].Push(g.Add("Text", "x256 y360 w520 c5E5E5E", L("mini.tip")))
g.SetFont("s14 bold", "Segoe UI")
pages[4].Push(g.Add("Text", "x240 y18 w560 c1A1A1A", L("tray.title")))
g.SetFont("s9", "Segoe UI")
pages[4].Push(g.Add("Text", "x240 y44 w560 c5E5E5E", L("tray.subtitle")))
pages[4].Push(g.Add("GroupBox", "x240 y75 w560 h138", Group("tray.micGroup")))
picUnmuted := g.Add("Picture", "x256 y100 w24 h24 Icon" (this.IconIdxUnmuted + 1), this.IconPathUnmuted)
pages[4].Push(picUnmuted)
pages[4].Push(g.Add("Text", "x290 y104 w130 c1A1A1A", L("tray.unmuted")))
btnChgUn := g.Add("Button", "x426 y99 w100 h28", L("tray.change"))
btnChgUn.OnEvent("Click", (*) => this.OnChangeIcon(1, picUnmuted))
pages[4].Push(btnChgUn)
picMuted := g.Add("Picture", "x256 y138 w24 h24 Icon" (this.IconIdxMuted + 1), this.IconPathMuted)
pages[4].Push(picMuted)
pages[4].Push(g.Add("Text", "x290 y142 w130 c1A1A1A", L("tray.muted")))
btnChgMu := g.Add("Button", "x426 y137 w100 h28", L("tray.change"))
btnChgMu.OnEvent("Click", (*) => this.OnChangeIcon(0, picMuted))
pages[4].Push(btnChgMu)
chkTrayMic := g.Add("CheckBox", "x256 y180 w520 c1A1A1A", L("tray.showMic"))
chkTrayMic.Value := this.ShowTrayMic ? 1 : 0
pages[4].Push(chkTrayMic)
pages[4].Push(g.Add("GroupBox", "x240 y222 w560 h138", Group("tray.spkGroup")))
picSpkOn := g.Add("Picture", "x256 y247 w24 h24 Icon" (this.SpkIconIdxOn + 1), this.SpkIconPathOn)
pages[4].Push(picSpkOn)
pages[4].Push(g.Add("Text", "x290 y251 w130 c1A1A1A", L("tray.spkActive")))
btnChgSpkOn := g.Add("Button", "x426 y246 w100 h28", L("tray.change"))
btnChgSpkOn.OnEvent("Click", (*) => this.OnChangeSpkIcon(1, picSpkOn))
pages[4].Push(btnChgSpkOn)
picSpkOff := g.Add("Picture", "x256 y285 w24 h24 Icon" (this.SpkIconIdxOff + 1), this.SpkIconPathOff)
pages[4].Push(picSpkOff)
pages[4].Push(g.Add("Text", "x290 y289 w130 c1A1A1A", L("tray.spkMuted")))
btnChgSpkOff := g.Add("Button", "x426 y284 w100 h28", L("tray.change"))
btnChgSpkOff.OnEvent("Click", (*) => this.OnChangeSpkIcon(0, picSpkOff))
pages[4].Push(btnChgSpkOff)
chkTraySpk := g.Add("CheckBox", "x256 y327 w520 c1A1A1A", L("tray.showSpk"))
chkTraySpk.Value := this.ShowTraySpk ? 1 : 0
pages[4].Push(chkTraySpk)
pages[4].Push(g.Add("GroupBox", "x240 y369 w560 h145", Group("tray.camGroup")))
camX := 256
for state in [[false, false], [true, false], [false, true], [true, true]] {
pages[4].Push(g.Add("Picture", "x" camX " y396 w24 h24", this.CamIconPath(state[1], state[2])))
camX += 32
}
g.SetFont("s8", "Segoe UI")
pages[4].Push(g.Add("Text", "x392 y390 w396 c5E5E5E", L("tray.camLegend")))
g.SetFont("s9", "Segoe UI")
chkTrayCam := g.Add("CheckBox", "x256 y480 w520 c1A1A1A", L("tray.showCam"))
chkTrayCam.Value := this.ShowTrayCam ? 1 : 0
pages[4].Push(chkTrayCam)
OnTrayIconToggle(chk, key) {
visible := chk.Value = 1
if (!visible && this.VisibleTrayIconCount() <= 1) {
chk.Value := 1
MsgBox(T("tray.oneIcon"), this.AppName, "Iconi Owner" g.Hwnd)
return
}
this.SetTrayIconVisible(key, visible)
this.SaveSettings()
this.NotifySettingsSaved()
}
chkTrayMic.OnEvent("Click", (*) => OnTrayIconToggle(chkTrayMic, "mic"))
chkTraySpk.OnEvent("Click", (*) => OnTrayIconToggle(chkTraySpk, "spk"))
chkTrayCam.OnEvent("Click", (*) => OnTrayIconToggle(chkTrayCam, "cam"))
g.SetFont("s14 bold", "Segoe UI")
pages[5].Push(g.Add("Text", "x240 y18 w560 c1A1A1A", L("system.title")))
g.SetFont("s9", "Segoe UI")
pages[5].Push(g.Add("Text", "x240 y44 w560 c5E5E5E", L("system.subtitle")))
pages[5].Push(g.Add("GroupBox", "x240 y75 w560 h130", Group("system.group")))
chkStart := g.Add("CheckBox", "x256 y100 w520 c1A1A1A", L("system.runOnStart"))
chkStart.Value := this.RunOnStart ? 1 : 0
pages[5].Push(chkStart)
OnInstantStartupToggle() {
this.RunOnStart := chkStart.Value = 1
this.ApplyStartup(this.RunOnStart)
this.SaveSettings()
this.NotifySettingsSaved()
}
chkStart.OnEvent("Click", (*) => OnInstantStartupToggle())
chkNotice := g.Add("CheckBox", "x256 y124 w520 c1A1A1A", L("system.startupNotice", T("startup.title")))
chkNotice.Value := this.ShowStartupBox ? 1 : 0
pages[5].Push(chkNotice)
chkNotice.OnEvent("Click", (*) => (this.ShowStartupBox := chkNotice.Value = 1, this.SaveSettings(), this.NotifySettingsSaved()))
btnSponsor := g.Add("Button", "x256 y156 w160 h32", "💖 " L("system.sponsor"))
btnSponsor.OnEvent("Click", (*) => Run("https://github.com/sponsors/Niptrion"))
pages[5].Push(btnSponsor)
pages[5].Push(g.Add("GroupBox", "x240 y210 w560 h280", Group("system.aboutGroup")))
g.SetFont("s12 bold", "Segoe UI")
pages[5].Push(g.Add("Text", "x256 y236 w528 c1A1A1A", this.AppName " v" this.Version))
g.SetFont("s9 bold", "Segoe UI")
pages[5].Push(g.Add("Text", "x256 y262 w528 c5E5E5E", L("system.tagline")))
g.SetFont("s9 norm", "Segoe UI")
pages[5].Push(g.Add("Text", "x256 y288 w528 c1A1A1A", L("system.about")))
pages[5].Push(g.Add("Text", "x256 y350 w528 c5E5E5E", "• " L("system.feature1") "`n• " L("system.feature2") "`n• " L("system.feature3")))
btnCredits := g.Add("Button", "x256 y432 w160 h34", "📜 " L("system.credits"))
btnCredits.OnEvent("Click", (*) => Run("https://github.com/xionraj/MuteGuard"))
pages[5].Push(btnCredits)
loop 4 {
pIdx := A_Index + 1
for c in pages[pIdx]
c.Visible := false
}
navItems := ["🎙️   " L("nav.audio"), "⌨️   " L("nav.shortcuts"), "🪟   " L("nav.mini"), "🎨   " L("nav.tray"), "⚙️   " L("nav.system")]
navBtns := []
activeIndicator := g.Add("Text", "x10 y76 w4 h36 Background0067C0")
currentPage := 1
this.SettingsPage := 1
SelectPage(arg1, arg2 := 0) {
idx := (arg2 = 0 ? arg1 : arg2)
if (idx = currentPage)
return
for c in pages[currentPage]
c.Visible := false
for c in pages[idx]
c.Visible := true
currentPage := idx
this.SettingsPage := idx
activeIndicator.Move(10, 74 + (idx - 1) * 44)
loop navBtns.Length {
navBtns[A_Index].SetFont((A_Index = idx ? "s9 bold" : "s9 norm"), "Segoe UI")
}
}
this.SelectSettingsPage := SelectPage
btnY := 74
loop navItems.Length {
idx := A_Index
btn := g.Add("Button", "x16 y" btnY " w182 h36 Left", " " navItems[idx])
btn.OnEvent("Click", ((i, *) => SelectPage(i)).Bind(idx))
navBtns.Push(btn)
btnY += 44
}
navBtns[1].SetFont("s9 bold", "Segoe UI")
; Interface language, at the bottom of the sidebar. The last entry adds a new language.
g.SetFont("s9 bold", "Segoe UI")
g.Add("Text", "x20 y468 w176 c1A1A1A BackgroundTrans", "🌐 " L("settings.language"))
g.SetFont("s9 norm", "Segoe UI")
langs := I18n.Available()
langNames := [], selLang := 1
for i, lang in langs {
langNames.Push(lang.Name)
if (lang.Code = I18n.Code)
selLang := i
}
langNames.Push("➕ " T("settings.addLanguage"))
ddLang := g.Add("DropDownList", "x16 y490 w182 r12 Choose" selLang, langNames)
OnLanguagePick(*) {
if (ddLang.Value > langs.Length) {
ddLang.Choose(selLang)
LanguageDialog.Show(g.Hwnd, (code, path) => MicController.ApplyLanguage(code))
return
}
code := langs[ddLang.Value].Code
if (code != I18n.Code)
SetTimer(() => MicController.ApplyLanguage(code), -1)    ; rebuilds this window
}
ddLang.OnEvent("Change", OnLanguagePick)
g.Add("Text", "x240 y525 w560 h1 0x10")
lblSavedStatus := g.Add("Text", "x240 y546 w420 c0F7B0F", L("settings.autoSave"))
lblSavedStatus.SetFont("s9", "Segoe UI")
this.SettingsSavedLbl := lblSavedStatus
btnDone := g.Add("Button", "x680 y538 w120 h34 Default", L("settings.done"))
btnDone.SetFont("s9 bold", "Segoe UI")
CloseSettings(*) {
if (LanguageDialog.Gui != "") {
try LanguageDialog.Gui.Destroy()
LanguageDialog.Gui := ""
}
this.SettingsGui := ""
this.SettingsDdMic := ""
this.SettingsDdSpk := ""
this.SettingsLblMicStatus := ""
this.SettingsLblSpkStatus := ""
this.SettingsLblMicPick := ""
this.SettingsSavedLbl := ""
this.CloseSettingsFn := ""
try g.Destroy()
}
this.CloseSettingsFn := CloseSettings
btnDone.OnEvent("Click", (*) => CloseSettings())
g.OnEvent("Close", (*) => CloseSettings())
g.OnEvent("Escape", (*) => CloseSettings())
g.Show("w830 h590")
if (startPage > 1 && startPage <= pages.Length)
SelectPage(startPage)
}
static MicPickLabel() => this.Ui(T(this.MuteAllMics ? "audio.micLabelAll" : "audio.micLabel"))
; Control and menu texts: "&" would underline the next letter, so it is doubled.
static Ui(text) => StrReplace(text, "&", "&&")
static M(key) => this.Ui(T(key))
; ---- Interface language ---------------------------------------------------------------
; Loads the language and rebuilds everything that shows text: tray menus and tooltips, and
; the windows that are open (Settings reopens on the same page).
static ApplyLanguage(code) {
I18n.Load(code)
this.Language := I18n.Code
this.SaveSettings()
this.SetupTray()
if (this.SpkTray != "")
this.SpkTray.Menu := this.BuildSpeakerMenu()
if (this.CamTray != "")
this.CamTray.Menu := this.BuildCameraMenu()
if (this.MiniGui != "") {
this.DestroyMiniWindow()
this.ShowMiniWindow()
}
if (this.MainGui != "") {
try this.MainGui.Destroy()
this.MainGui := ""
this.ShowGUI()
}
if (this.SettingsGui != "") {
page := this.SettingsPage
if this.CloseSettingsFn
this.CloseSettingsFn.Call()
this.ShowSettings(page)
}
this.UpdateState()
}
; ---- Device menu: Ctrl+right-click on a tray icon -------------------------------------
; kind: "mic", "spk" or "cam". Built each time, so it lists the devices connected now.
static ShowDevicePicker(kind, hwnd := 0) {
m := Menu()
if (kind = "cam") {
this.AddCameraItems(m)
} else {
try this.EnumerateDevices()
isMic := kind = "mic"
this.AddMenuNote(m, T(isMic ? "picker.micTitle" : "picker.spkTitle"))
if (isMic && (this.MuteAllMics || this.MicAll.Active))
this.AddMenuNote(m, T("picker.muteAllMics"))
m.Add()
devices := isMic ? this.AvailableMics : this.AvailableSpeakers
current := isMic ? this.CurrentMicName : this.CurrentSpeakerName
if (devices.Count = 0)
this.AddMenuNote(m, T(isMic ? "device.noMic" : "device.noSpk"))
for name in devices {
label := this.Ui(name)
pick := isMic ? ((n, *) => MicController.SelectMic(n)).Bind(name)
: ((n, *) => MicController.SelectSpeaker(n)).Bind(name)
m.Add(label, pick)
if (name = current)
m.Check(label)
}
this.AddBluetoothItems(m, kind)
; Pairing a new headset is done in Windows' Bluetooth page.
m.Add()
m.Add(this.M("picker.bluetooth"), (*) => MicController.OpenBluetoothDevices())
}
; Kept until the next menu: the clicked item's function runs after Show() returns, and a
; freed Menu would take its items with it.
this.PickerMenu := m
DllCall("SetForegroundWindow", "Ptr", hwnd ? hwnd : A_ScriptHwnd)
m.Show()
}
static PickerMenu := ""
; Paired Bluetooth headsets, one line each: "Connect <name>" when disconnected (a paired
; headset that is off has no device in the list above), "Disconnect <name>" when connected.
static AddBluetoothItems(m, kind) {
headsets := []
try headsets := BluetoothAudio.Devices()
if (headsets.Length = 0)
return
m.Add()
this.AddMenuNote(m, T("picker.btTitle"))
used := Map()
for dev in headsets {
label := this.Ui(T(dev.connected ? "picker.btDisconnect" : "picker.btConnect", dev.name))
while used.Has(label)                     ; two headsets with the same name
label .= " "
used[label] := true
action := dev.connected ? ((d, *) => MicController.DisconnectBluetooth(d)).Bind(dev)
: ((d, k, *) => MicController.ConnectBluetooth(d, k)).Bind(dev, kind)
m.Add(label, action)
}
}
; ---- Bluetooth headsets: connect / disconnect ----------------------------------------
; After a connect request, HushDot watches for the headset's device (the microphone when
; asked from the microphone menu, the output otherwise) and then selects it like a pick in the
; list, so it also becomes the Windows default. Windows does not move its default back to a
; headset by itself when it reconnects.
static BtWatch := ""        ; {device, kind, wanted, deadline} while waiting
static BtWatchTimer := ""
static BT_WAIT_MS := 10000
static BT_POLL_MS := 500
static ConnectBluetooth(device, kind) {
sent := 0
try sent := BluetoothAudio.Send(device, BluetoothAudio.ONESHOT_RECONNECT)
if (sent = 0) {
this.Notify(T("notify.btFailed", device.name), this.AppName, "Icon!")
return
}
wanted := kind = "mic" ? device.captureName : device.renderName
this.BtWatch := {device: device, kind: kind, wanted: wanted, deadline: A_TickCount + this.BT_WAIT_MS}
if !this.BtWatchTimer
this.BtWatchTimer := ObjBindMethod(this, "CheckBluetoothConnect")
SetTimer(this.BtWatchTimer, this.BT_POLL_MS)
}
static CheckBluetoothConnect() {
w := this.BtWatch
if !IsObject(w) {
SetTimer(this.BtWatchTimer, 0)
return
}
try this.EnumerateDevices()
isMic := w.kind = "mic"
list := isMic ? this.AvailableMics : this.AvailableSpeakers
if (w.wanted != "" && list.Has(w.wanted)) {
this.StopBluetoothWatch()
isMic ? this.SelectMic(w.wanted) : this.SelectSpeaker(w.wanted)
this.Notify(T("notify.btConnected", w.device.name), this.AppName)
return
}
; A headset without a device of this kind (e.g. no microphone): connected is enough.
if (w.wanted = "" && this.BluetoothConnected(w.device)) {
this.StopBluetoothWatch()
this.Notify(T("notify.btConnected", w.device.name), this.AppName)
return
}
if (A_TickCount > w.deadline) {
this.StopBluetoothWatch()
this.Notify(T("notify.btFailed", w.device.name), this.AppName, "Icon!")
}
}
static StopBluetoothWatch() {
this.BtWatch := ""
if this.BtWatchTimer
SetTimer(this.BtWatchTimer, 0)
}
static BluetoothConnected(device) {
try {
for dev in BluetoothAudio.Devices()
if (dev.name = device.name && dev.connected)
return true
}
return false
}
static DisconnectBluetooth(device) {
this.StopBluetoothWatch()
sent := 0
try sent := BluetoothAudio.Send(device, BluetoothAudio.ONESHOT_DISCONNECT)
if (sent = 0)
this.Notify(T("notify.btDisconnectFailed", device.name), this.AppName, "Icon!")
}
; A greyed-out line used as a title or explanation inside a menu.
static AddMenuNote(m, text) {
label := this.Ui(text)
m.Add(label, (*) => 0)
m.Disable(label)
}
; Windows has no default camera: each app picks its own. The menu lists the cameras and
; opens the Windows camera settings, where each one can be set up.
static AddCameraItems(m) {
this.AddMenuNote(m, T("picker.camTitle"))
this.AddMenuNote(m, T("picker.camNote"))
m.Add()
cams := this.GetCameras()
if (cams.Length = 0)
this.AddMenuNote(m, T("picker.noCam"))
for name in cams
m.Add(this.Ui(name), (*) => MicController.OpenCameraSettings())
m.Add()
m.Add(this.M("menu.openCamera"), (*) => MicController.OpenCameraApp())
this.SafeMenuSetIcon(m, this.M("menu.openCamera"), this.CamIconPath(true, false), 0)
m.Add(this.M("picker.camSettings"), (*) => MicController.OpenCameraSettings())
}
static OpenCameraSettings() {
try Run("ms-settings:camera")
}
; Settings > Bluetooth & devices > Devices.
static OpenBluetoothDevices() {
try Run("ms-settings:bluetooth")
}
; Names of the cameras that are connected and working (read-only WMI query).
static GetCameras() {
names := [], seen := Map()
try {
wmi := ComObjGet("winmgmts:{impersonationLevel=impersonate}!\\.\root\cimv2")
for dev in wmi.ExecQuery("SELECT Name, Status FROM Win32_PnPEntity WHERE PNPClass = 'Camera' OR PNPClass = 'Image'") {
try {
name := dev.Name
if (name != "" && dev.Status = "OK" && !seen.Has(name)) {
seen[name] := true
names.Push(name)
}
}
}
}
return names
}
; Ctrl+right-click on the microphone icon (AutoHotkey's own tray icon) opens the device menu
; instead of the normal menu. Returning a value stops AutoHotkey from showing its own menu.
; Ctrl is read when the button goes down, so releasing it a little before the button still counts.
static MicCtrlClick := false
static OnMicTrayNotify(wParam, lParam, msg, hwnd) {
if (hwnd != A_ScriptHwnd)
return
event := lParam & 0xFFFF
if (event = 0x204)                                  ; WM_RBUTTONDOWN
this.MicCtrlClick := IsCtrlHeld()
if !((event = 0x204 || event = 0x205) && (this.MicCtrlClick || IsCtrlHeld()))
return
if (event = 0x205) {                                ; WM_RBUTTONUP
this.MicCtrlClick := false
SetTimer(() => MicController.ShowDevicePicker("mic"), -1)
}
return 1
}
static OnRefreshMics(*) {
this.AutoRefreshDevices()
MicController.Notify(T("notify.micsRefreshed"), this.AppName, "Iconi")
}
static OnRefreshSpeakers(*) {
this.AutoRefreshDevices()
MicController.Notify(T("notify.spksRefreshed"), this.AppName, "Iconi")
}
static ApplyStartup(enable) {
shortcut := A_Startup "\HushDot.lnk"
if enable {
; Point at the AutoHotkey interpreter, not at the .ahk file: per-user installs may not
; associate .ahk files with AutoHotkey, and a shortcut to the script would then do nothing.
; A compiled HushDot.exe is its own interpreter (and carries the app icon), so it is the
; target itself. The script version uses icons\app.ico for the shortcut icon.
if A_IsCompiled {
FileCreateShortcut(A_ScriptFullPath, shortcut, A_ScriptDir, "--autostart", "HushDot", A_ScriptFullPath, "", 1)
} else {
appIcon := A_ScriptDir "\icons\app.ico", appIdx := 1
if !FileExist(appIcon)
appIcon := this.ResolveIconPath(this.IconPathUnmuted), appIdx := this.IconIdxUnmuted + 1
FileCreateShortcut(A_AhkPath, shortcut, A_ScriptDir, '"' A_ScriptFullPath '" --autostart', "HushDot", appIcon, "", appIdx)
}
} else if FileExist(shortcut) {
FileDelete(shortcut)
}
}
static ChooseIcon(&path, &idx, hParent := 0) {
buf := Buffer(520, 0)
StrPut(path, buf, "UTF-16")
if DllCall("shell32\PickIconDlg", "Ptr", hParent, "Ptr", buf, "UInt", 260, "Int*", &idx) {
path := StrGet(buf, "UTF-16")
return true
}
return false
}
static OnChangeIcon(isUnmuted, picCtrl) {
path := (isUnmuted ? this.IconPathUnmuted : this.IconPathMuted)
idx  := (isUnmuted ? this.IconIdxUnmuted  : this.IconIdxMuted)
if this.ChooseIcon(&path, &idx) {
try picCtrl.Value := "*Icon" (idx + 1) " " path
if isUnmuted {
this.IconPathUnmuted := path
this.IconIdxUnmuted  := idx
} else {
this.IconPathMuted := path
this.IconIdxMuted  := idx
}
this.SaveSettings()
this.UpdateTrayMenuIcons()
this.UpdateState()
this.NotifySettingsSaved()
}
}
static ToggleStartup() {
this.RunOnStart := !this.RunOnStart
this.ApplyStartup(this.RunOnStart)
this.SaveSettings()
this.NotifySettingsSaved()
}
static OnChangeSpkIcon(isOn, picCtrl) {
path := isOn ? this.SpkIconPathOn : this.SpkIconPathOff
idx  := isOn ? this.SpkIconIdxOn  : this.SpkIconIdxOff
if this.ChooseIcon(&path, &idx) {
try picCtrl.Value := "*Icon" (idx + 1) " " path
if isOn {
this.SpkIconPathOn := path
this.SpkIconIdxOn  := idx
} else {
this.SpkIconPathOff := path
this.SpkIconIdxOff  := idx
}
this.SaveSettings()
this.UpdateSpeakerTrayIcon()
this.NotifySettingsSaved()
}
}
}
; Whether Ctrl is held right now. GetKeyState("Ctrl") is not used: without a keyboard hook it
; reads this program's own copy of the keyboard state, which stays out of date while HushDot is
; not the active window (a tray click usually came first, and only the second one saw Ctrl).
IsCtrlHeld() => (DllCall("GetAsyncKeyState", "Int", 0x11, "Short") & 0x8000) != 0   ; VK_CONTROL
; A tray icon of our own. AutoHotkey manages only one tray icon per script (the microphone),
; so the speaker and camera icons are added through Shell_NotifyIcon directly.
class ExtraTrayIcon {
__New(uid, onLeftClick, menu, onCtrlRight := "") {
this.Uid := uid
this.OnLeftClick := onLeftClick
this.Menu := menu                  ; replaced when the interface language changes
this.OnCtrlRight := onCtrlRight    ; Ctrl+right-click: called with this icon's window handle
this.MsgId := 0x8000 + uid         ; callback message in the WM_APP range (speaker 3, camera 4)
this.Gui := "", this.Nid := "", this.Handler := ""
this.Path := "", this.Idx := 0, this.Tip := "", this.LastClick := 0, this.AddRetries := 0
}
IsShown => this.Nid != ""
; Adds the icon, or updates it when it is already shown.
Show(path, idx, tip) {
Critical                           ; the 1 s state timer must not run in the middle of this
if this.IsShown
return this.Update(path, idx, tip)
this.Gui := Gui("-Caption +ToolWindow")
this.Gui.Show("x-32000 y-32000 w1 h1 Hide")
cbSize := A_PtrSize = 8 ? 976 : 956
nid := Buffer(cbSize, 0)
NumPut("UInt", cbSize, nid, 0)
NumPut("Ptr", this.Gui.Hwnd, nid, A_PtrSize = 8 ? 8 : 4)
NumPut("UInt", this.Uid, nid, A_PtrSize = 8 ? 16 : 8)
NumPut("UInt", 0x87, nid, A_PtrSize = 8 ? 20 : 12)          ; NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP
NumPut("UInt", this.MsgId, nid, A_PtrSize = 8 ? 24 : 16)
this.Nid := nid
this.SetIconAndTip(path, idx, tip)
this.Handler := ObjBindMethod(this, "OnTrayMsg")
OnMessage(this.MsgId, this.Handler)
; Legacy callback mode (no NIM_SETVERSION): LOWORD(lParam) is the mouse message.
added := DllCall("shell32\Shell_NotifyIconW", "UInt", 0, "Ptr", nid)  ; NIM_ADD
; At logon the shell may not be ready yet: try again a few times.
if (!added && this.AddRetries < 5) {
this.AddRetries += 1
SetTimer(ObjBindMethod(this, "Recreate"), -3000)
} else if added {
this.AddRetries := 0
}
}
Update(path, idx, tip) {
Critical
if !this.IsShown
return
if (path = this.Path && idx = this.Idx && tip = this.Tip)
return
this.SetIconAndTip(path, idx, tip)
NumPut("UInt", 0x86, this.Nid, A_PtrSize = 8 ? 20 : 12)     ; NIF_ICON | NIF_TIP | NIF_SHOWTIP
DllCall("shell32\Shell_NotifyIconW", "UInt", 1, "Ptr", this.Nid)  ; NIM_MODIFY
}
SetIconAndTip(path, idx, tip) {
iconOffset := A_PtrSize = 8 ? 32 : 20
old := NumGet(this.Nid, iconOffset, "Ptr")
size := DllCall("GetSystemMetrics", "Int", 49)              ; SM_CXSMICON, scaled for the display
hIcon := 0
try hIcon := LoadPicture(path, "w" size " h" size " Icon" (idx + 1), &imgType)
NumPut("Ptr", hIcon, this.Nid, iconOffset)
if old
DllCall("DestroyIcon", "Ptr", old)
StrPut(SubStr(tip, 1, 127), this.Nid.Ptr + (A_PtrSize = 8 ? 40 : 24), 128, "UTF-16")
this.Path := path, this.Idx := idx, this.Tip := tip
}
Hide() {
Critical
if this.IsShown
DllCall("shell32\Shell_NotifyIconW", "UInt", 2, "Ptr", this.Nid)  ; NIM_DELETE
this.Release()
}
Release() {
Critical
if this.Handler
OnMessage(this.MsgId, this.Handler, 0)
if this.Nid {
old := NumGet(this.Nid, A_PtrSize = 8 ? 32 : 20, "Ptr")
if old
DllCall("DestroyIcon", "Ptr", old)
}
if (this.Gui != "")
try this.Gui.Destroy()
this.Gui := "", this.Nid := "", this.Handler := "", this.Path := "", this.Tip := ""
}
; After Explorer restarts (or the taskbar is recreated) add the icon again. The old one is
; deleted first: if the shell still has it, this avoids a duplicate; if not, it fails harmlessly.
Recreate() {
Critical
if !this.IsShown
return
path := this.Path, idx := this.Idx, tip := this.Tip
this.Hide()
this.Show(path, idx, tip)
}
OnTrayMsg(wParam, lParam, msg, hwnd) {
if (this.Gui = "" || hwnd != this.Gui.Hwnd)
return
event := lParam & 0xFFFF
if (event = 0x202) {                                          ; WM_LBUTTONUP
if (A_TickCount - this.LastClick < 300)
return
this.LastClick := A_TickCount
this.OnLeftClick.Call()
} else if (event = 0x205 || event = 0x204) {                  ; right button
DllCall("SetForegroundWindow", "Ptr", this.Gui.Hwnd)
if (this.OnCtrlRight && IsCtrlHeld())
this.OnCtrlRight.Call(this.Gui.Hwnd)
else if this.Menu
this.Menu.Show()
}
}
}
MicController.Init()