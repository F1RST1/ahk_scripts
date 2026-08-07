
#Requires AutoHotkey v2.0

!F3:: {

    for hwnd in WinGetList("ahk_class CabinetWClass")
        WinClose(hwnd)


}
