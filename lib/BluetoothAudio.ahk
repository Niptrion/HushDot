; Paired Bluetooth headsets: list them and ask Windows' Bluetooth audio driver to connect or
; disconnect one. Windows keeps a paired headset's audio endpoints while it is disconnected
; (state "unplugged"); each endpoint's topology leads to the driver's kernel-streaming filter,
; which accepts the KSPROPSETID_BtAudio one-shot requests (documented in the Windows Driver Kit,
; Windows 7 and later). A request only starts the attempt: the caller watches the endpoints to
; see whether the headset really connected. Headsets with their own vendor driver may ignore it.
class BluetoothAudio {
static ONESHOT_RECONNECT  := 0
static ONESHOT_DISCONNECT := 1
static DEVICE_STATE_ACTIVE := 1
; Active or unplugged (paired, not connected). Endpoints the user disabled in Windows, or that
; belong to a removed device, are left out: connecting them could never succeed.
static STATE_MASK := 0x1 | 0x8

; One entry per physical headset (endpoints grouped by Windows' ContainerId):
;   {name, connected, renderName, captureName, filters: [filter ids]}
; renderName / captureName are the endpoint names Windows and HushDot list when connected
; ("" when the headset has no endpoint of that kind). Throws if Core Audio is unavailable.
static Devices() {
byCont := Map(), order := []
enumr := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
for flow in [0, 1] {
for ep in this.BluetoothEndpoints(enumr, flow) {
if !byCont.Has(ep.cont) {
byCont[ep.cont] := {name: "", connected: false, renderName: "", captureName: "",
renderIsMusic: false, filters: [], seen: Map()}
order.Push(ep.cont)
}
d := byCont[ep.cont]
if (ep.state = this.DEVICE_STATE_ACTIVE)
d.connected := true
isMusic := !InStr(ep.filter, "BTHHFENUM")   ; A2DP (music) rather than hands-free
if (flow = 0 && (d.renderName = "" || (isMusic && !d.renderIsMusic))) {
d.renderName := ep.name
d.renderIsMusic := isMusic
}
if (flow = 1 && d.captureName = "")
d.captureName := ep.name
if (d.name = "" || (flow = 0 && isMusic))
d.name := this.HeadsetName(ep.name)
if !d.seen.Has(ep.filter) {
d.seen[ep.filter] := true
d.filters.Push(ep.filter)
}
}
}
list := []
for cont in order {
d := byCont[cont]
list.Push({name: d.name, connected: d.connected, renderName: d.renderName,
captureName: d.captureName, filters: d.filters})
}
return list
}
; Sends the one-shot request to every filter of the headset. Returns how many accepted it.
static Send(device, request) {
enumr := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
iidKs := this.Guid("{28F54685-06FD-11D2-B27A-00A0C9223196}")   ; IKsControl
prop := Buffer(24, 0)                                            ; KSPROPERTY
DllCall("ole32\CLSIDFromString", "Str", "{7FA06C40-B8F6-4C7E-8556-E8C33A12E54D}", "Ptr", prop, "HRESULT")
NumPut("UInt", request, prop, 16)                                ; Id
NumPut("UInt", 1, prop, 20)                                      ; Flags: KSPROPERTY_TYPE_GET
sent := 0
for filter in device.filters {
try {
ComCall(5, enumr, "WStr", filter, "Ptr*", &pDev := 0)        ; IMMDeviceEnumerator::GetDevice
dev := ComValue(13, pDev)
ComCall(3, dev, "Ptr", iidKs, "UInt", 23, "Ptr", 0, "Ptr*", &pKs := 0)   ; Activate
ks := ComValue(13, pKs)
ComCall(3, ks, "Ptr", prop, "UInt", 24, "Ptr", 0, "UInt", 0, "UInt*", &returned := 0)   ; KsProperty
sent++
}
}
return sent
}
; Filters of Windows' Bluetooth audio driver: BTHENUM (music, A2DP) or BTHHFENUM (hands-free).
static IsBluetoothFilter(deviceId) => RegExMatch(deviceId, "i)\bBTH(HF)?ENUM#") > 0
; "Fones de ouvido (JBL T450BT)" or "Headset (JBL T450BT Hands-Free)" -> "JBL T450BT".
static HeadsetName(endpointName) {
name := RegExMatch(endpointName, "\((.+)\)\s*$", &m) ? m[1] : endpointName
return Trim(RegExReplace(name, "i)\s+Hands-Free$"))
}
; Endpoints of one data flow, in any state, whose topology connects to a Bluetooth filter:
; [{name, state, cont, filter}].
static BluetoothEndpoints(enumr, flow) {
static pkName := "", pkCont := "", iidTopo := ""
if (pkName = "") {
pkName := this.PropKey("{a45c254e-df1c-4efd-8020-67d146a850e0}", 14)   ; PKEY_Device_FriendlyName
pkCont := this.PropKey("{8C7ED206-3F8A-4827-B3AB-AE9E1FAEFC6C}", 2)    ; PKEY_Device_ContainerId
iidTopo := this.Guid("{2A07407E-6497-4A18-9787-32F79BD0D98F}")         ; IDeviceTopology
}
found := []
ComCall(3, enumr, "Int", flow, "UInt", this.STATE_MASK, "Ptr*", &pColl := 0)
coll := ComValue(13, pColl)
ComCall(3, coll, "UInt*", &count := 0)
loop count {
try {
ComCall(4, coll, "UInt", A_Index - 1, "Ptr*", &pDev := 0)
dev := ComValue(13, pDev)
filter := this.BluetoothFilterOf(dev, iidTopo)
if (filter = "")
continue
ComCall(6, dev, "UInt*", &state := 0)
ComCall(4, dev, "UInt", 0, "Ptr*", &pStore := 0)   ; OpenPropertyStore(STGM_READ)
store := ComValue(13, pStore)
name := this.ReadString(store, pkName)
cont := this.ReadGuid(store, pkCont)
if (name != "" && cont != "")
found.Push({name: name, state: state, cont: cont, filter: filter})
}
}
return found
}
; Device id of the Bluetooth filter this endpoint connects to, or "".
static BluetoothFilterOf(dev, iidTopo) {
ComCall(3, dev, "Ptr", iidTopo, "UInt", 23, "Ptr", 0, "Ptr*", &pTopo := 0)
topo := ComValue(13, pTopo)
ComCall(3, topo, "UInt*", &nConn := 0)
loop nConn {
try {
ComCall(4, topo, "UInt", A_Index - 1, "Ptr*", &pConn := 0)
conn := ComValue(13, pConn)
ComCall(10, conn, "Ptr*", &pOther := 0)            ; IConnector::GetDeviceIdConnectedTo
other := StrGet(pOther, "UTF-16")
DllCall("ole32\CoTaskMemFree", "Ptr", pOther)
if this.IsBluetoothFilter(other)
return other
}
}
return ""
}
static ReadString(store, pkey) {
pv := Buffer(24, 0)
ComCall(5, store, "Ptr", pkey, "Ptr", pv)
value := NumGet(pv, 0, "UShort") = 31 ? StrGet(NumGet(pv, 8, "Ptr"), "UTF-16") : ""   ; VT_LPWSTR
DllCall("ole32\PropVariantClear", "Ptr", pv)
return value
}
static ReadGuid(store, pkey) {
pv := Buffer(24, 0)
ComCall(5, store, "Ptr", pkey, "Ptr", pv)
value := ""
if (NumGet(pv, 0, "UShort") = 72) {                    ; VT_CLSID
sb := Buffer(80)
DllCall("ole32\StringFromGUID2", "Ptr", NumGet(pv, 8, "Ptr"), "Ptr", sb, "Int", 40)
value := StrGet(sb, "UTF-16")
}
DllCall("ole32\PropVariantClear", "Ptr", pv)
return value
}
static Guid(text) {
buf := Buffer(16)
DllCall("ole32\CLSIDFromString", "Str", text, "Ptr", buf, "HRESULT")
return buf
}
static PropKey(fmtid, pid) {
buf := Buffer(20)
DllCall("ole32\CLSIDFromString", "Str", fmtid, "Ptr", buf, "HRESULT")
NumPut("UInt", pid, buf, 16)
return buf
}
}
