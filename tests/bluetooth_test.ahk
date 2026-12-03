; Tests for the Bluetooth headset helpers that need no hardware. No window is shown and
; nothing is sent to any device. Run from PowerShell:
;   & "$env:LOCALAPPDATA\Programs\AutoHotkey\v2\AutoHotkey64.exe" /ErrorStdOut=UTF-8 tests\bluetooth_test.ahk | Out-String
; Prints one line per failure and a summary; the exit code is the number of failures.
#Requires AutoHotkey v2.0
#NoTrayIcon
#Include %A_LineFile%\..\..\lib\BluetoothAudio.ahk

global Failures := 0, Passed := 0
Check(name, actual, expected) {
global Failures, Passed
if (actual == expected) {
Passed++
return
}
Failures++
FileAppend("FAIL " name ": got [" actual "], expected [" expected "]`n", "*", "UTF-8")
}

; ---- HeadsetName: the headset's name from one of its endpoint names ----------------------
Check("music output", BluetoothAudio.HeadsetName("Fones de ouvido (JBL T450BT)"), "JBL T450BT")
Check("hands-free", BluetoothAudio.HeadsetName("Headset (JBL T450BT Hands-Free)"), "JBL T450BT")
Check("hands-free case", BluetoothAudio.HeadsetName("Headset (QCY H3 Lite hands-free)"), "QCY H3 Lite")
Check("English output", BluetoothAudio.HeadsetName("Headphones (AirPods Pro)"), "AirPods Pro")
Check("parentheses inside", BluetoothAudio.HeadsetName("Headphones (Buds (2) Pro)"), "Buds (2) Pro")
Check("no parentheses", BluetoothAudio.HeadsetName("My Headset"), "My Headset")
Check("Hands-Free only at the end", BluetoothAudio.HeadsetName("Headset (Hands-Free Kit 2)"), "Hands-Free Kit 2")

; ---- IsBluetoothFilter: only Windows' Bluetooth audio driver filters ---------------------
a2dp := "{2}.\\?\bthenum#{0000110b-0000-1000-8000-00805f9b34fb}_vid&0001004c_pid&2014#8&2a6b2f1&0&b0be83000000_c00000000#{6994ad04-93ef-11d0-a3cc-00a0c9223196}\wave"
hfp  := "{2}.\\?\BTHHFENUM#{0000111e-0000-1000-8000-00805f9b34fb}_VID&0001004c#8&1c7b&0&B0BE83000000_C00000000#{6994ad04-93ef-11d0-a3cc-00a0c9223196}\wave"
usb  := "{2}.\\?\usb#vid_046d&pid_085c&mi_02#7&2bda&0&0002#{6994ad04-93ef-11d0-a3cc-00a0c9223196}\global"
hda  := "{2}.\\?\hdaudio#func_01&ven_10de&dev_00a3#5&1e47&0&0001#{6994ad04-93ef-11d0-a3cc-00a0c9223196}\singlelineouttopo"
Check("A2DP filter", BluetoothAudio.IsBluetoothFilter(a2dp), true)
Check("hands-free filter", BluetoothAudio.IsBluetoothFilter(hfp), true)
Check("USB webcam filter", BluetoothAudio.IsBluetoothFilter(usb), false)
Check("HD audio filter", BluetoothAudio.IsBluetoothFilter(hda), false)
Check("bth inside another word", BluetoothAudio.IsBluetoothFilter("{2}.\\?\usb#mybthenumx#"), false)

FileAppend(Failures ? "FAILED " Failures " (" Passed " passed)`n" : "OK (" Passed " passed)`n", "*", "UTF-8")
ExitApp(Failures)
