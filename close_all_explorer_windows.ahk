#Requires AutoHotkey v2.0  
Persistent  
  
CloseAllExplorers(*) {  
    for hwnd in WinGetList("ahk_class CabinetWClass")  
        WinClose(hwnd)  
}  
  
A_TrayMenu.Add("Close all Explorer windows", CloseAllExplorers)  
A_TrayMenu.Default := "Close all Explorer windows"  
A_TrayMenu.ClickCount := 1
