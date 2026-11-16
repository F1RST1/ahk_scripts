#Requires AutoHotkey v2.0  
  
; ---- 自动请求管理员权限 ----  
if !A_IsAdmin {  
    try {  
        Run '*RunAs "' A_AhkPath '" "' A_ScriptFullPath '"'  
        ExitApp  
    } catch {  
        MsgBox "需要管理员权限运行，请右键 -> 以管理员身份运行"  
        ExitApp  
    }  
}  
  
Persistent  
SetTimer Watch, 200  
  
LogFile := A_ScriptDir "\ime_log.txt"  
Log(msg) {  
    global LogFile  
    FileAppend FormatTime(, "HH:mm:ss.") A_MSec " | " msg "`n", LogFile, "UTF-8"  
}  
  
Watch() {  
    static savedHKL := 0  
    static pendingHKL := 0            ; 挂起恢复用的独立副本，不被 ENTER 覆盖  
    static inAnyDesk := false  
    static pendingRestore := false    ; 离开到 shell 时挂起，等真实窗口再恢复  
    static enForced := false          ; 本次 AnyDesk 会话内是否已发过强制英文  
  
    hwnd := WinExist("A")  
    proc := hwnd ? WinGetProcessName("ahk_id " hwnd) : ""  
    cls  := hwnd ? WinGetClass("ahk_id " hwnd) : ""  
    isAnyDesk := hwnd && proc = "anydesk608.exe"  
    isShell := hwnd && (proc = "explorer.exe")  
        && (cls = "Shell_TrayWnd" || cls = "Progman" || cls = "WorkerW")  
  
    ; ---- 挂起的恢复：前台变成真实应用窗口时执行 ----  
    if pendingRestore && hwnd && !isAnyDesk && !isShell {  
        pendingRestore := false  
        info := GetFocusedInfo(hwnd)  
        target := info.focus || hwnd  
        Log("PENDING restore HKL=" Format("0x{:X}", pendingHKL)  
            " -> " proc " class=" cls " focus=" target)  
        try PostMessage 0x50, 0, pendingHKL, , "ahk_id " target  
        catch as e  
            Log("PostMessage(pending) failed: " e.Message " err=" A_LastError)  
        pendingHKL := 0  
    }  
  
    if isAnyDesk {
        info := GetFocusedInfo(hwnd)
        if !inAnyDesk {
            inAnyDesk := true
            enForced := false
            if pendingRestore {
                ; 回到 AnyDesk：取消挂起，并沿用进入前的原始布局
                pendingRestore := false
                savedHKL := pendingHKL
                pendingHKL := 0
                Log("cancel pending restore (back to AnyDesk), keep savedHKL="
                    Format("0x{:X}", savedHKL))
            } else {
                savedHKL := info.hkl
            }
            Log("ENTER AnyDesk, saved HKL=" Format("0x{:X}", savedHKL)
                " focus=" info.focus
                " focusClass=" (info.focus ? WinGetClass("ahk_id " info.focus) : "?"))
        }
        if (info.hkl & 0xFFFF) != 0x0409 {  
            if !enForced {  
                enForced := true  
                Log("non-EN layout " Format("0x{:X}", info.hkl) ", forcing EN")  
                try PostMessage 0x50, 0, 0x0409, , "ahk_id " (info.focus || hwnd)  
                catch as e  
                    Log("PostMessage(EN) failed: " e.Message " err=" A_LastError)  
            }  
        } else {  
            enForced := false   ; 已是英文，下次变中文时再发  
        }  
    } else if inAnyDesk {  
        inAnyDesk := false  
        enForced := false  
        Sleep 50  
        hwnd := WinExist("A")  
        proc := hwnd ? WinGetProcessName("ahk_id " hwnd) : ""  
        cls  := hwnd ? WinGetClass("ahk_id " hwnd) : ""  
        isShell := hwnd && (proc = "explorer.exe")  
            && (cls = "Shell_TrayWnd" || cls = "Progman" || cls = "WorkerW")  
  
        if isShell {  
            ; 桌面/任务栏：挂起恢复，等下一个真实窗口  
            pendingRestore := true  
            pendingHKL := savedHKL    ; 独立保存，不被后续 ENTER 覆盖  
            Log("LEAVE AnyDesk -> SHELL, pending restore HKL="  
                Format("0x{:X}", pendingHKL))  
        } else if savedHKL && hwnd {  
            info := GetFocusedInfo(hwnd)  
            target := info.focus || hwnd  
            Log("LEAVE AnyDesk, restore HKL=" Format("0x{:X}", savedHKL)  
                " -> " proc " class=" cls " focus=" target)  
            try PostMessage 0x50, 0, savedHKL, , "ahk_id " target  
            catch as e  
                Log("PostMessage(restore) failed: " e.Message " err=" A_LastError)  
            savedHKL := 0  
            Sleep 50  
            verify := GetFocusedInfo(hwnd)  
            Log("verify: HKL=" Format("0x{:X}", verify.hkl))  
        }  
    }  
}  
  
; 返回 {hkl, focus}: 焦点控件线程的 HKL + 焦点控件句柄  
GetFocusedInfo(hwnd) {  
    tid := DllCall("GetWindowThreadProcessId", "Ptr", hwnd, "Ptr", 0, "UInt")  
    focus := 0  
    gti := Buffer(72, 0)  
    NumPut("UInt", gti.Size, gti, 0)  
    if DllCall("GetGUIThreadInfo", "UInt", tid, "Ptr", gti) {  
        if focus := NumGet(gti, 16, "Ptr")  
            tid := DllCall("GetWindowThreadProcessId", "Ptr", focus, "Ptr", 0, "UInt")  
    }  
    return {hkl: DllCall("GetKeyboardLayout", "UInt", tid, "Ptr"), focus: focus}  
}

; ============================================================  
; AnyDesk 输入法固定英文脚本  
;  
; 功能：  
;   1. AnyDesk (anydesk608.exe) 前台时，强制键盘布局为英文 (0x0409)  
;   2. 离开 AnyDesk 时，恢复进入前保存的键盘布局  
;   3. 离开到桌面/任务栏 (shell) 时挂起恢复，等下一个真实窗口再补发  
;  
; 原理：  
;   - 键盘布局是按线程的。用 GetGUIThreadInfo 找到前台窗口的  
;     hwndFocus 控件，对其所在线程 GetKeyboardLayout 读布局，  
;     PostMessage WM_INPUTLANGCHANGEREQUEST (0x50) 切换布局。  
;   - 必须发给焦点控件而非顶层窗口，否则部分应用不生效。  
;   - 判断语言用 HKL 低 16 位：(hkl & 0xFFFF)，英文=0x0409，  
;     中文拼音=0x0804（完整 HKL 如 0x8040804）。  
;  
; 已知限制：  
;   - 微软拼音是 TSF 输入法，IMM32 (ImmGetContext/IMC_*) 对其无效，  
;     无法读写拼音内部的中/英模式；但正常应用的该模式按线程记忆，  
;     恢复布局后即为原模式，无需处理。  
;   - 桌面/任务栏 (Shell_TrayWnd/Progman/WorkerW 等) 无输入上下文，  
;     不做恢复；任务栏语言指示器可能显示"英"，不影响实际输入。  
;   - 需以管理员运行，否则 PostMessage 会被 UIPI 拦截。  
;   - 启动时的 UAC 提权切换可能导致 AnyDesk 远程画面黑块，  
;     Win+D 触发全屏重绘可恢复；建议用任务计划程序预提权启动。  
;  
; 状态机：  
;   inAnyDesk      - 当前是否在 AnyDesk 内  
;   savedHKL       - 进入 AnyDesk 前的布局（回 AnyDesk 取消 pending  
;                    时沿用 pendingHKL，避免保存到被强制的英文）  
;   enForced       - 本次会话是否已发过强制英文（每次切换只发一次）  
;   pendingRestore - 离开到 shell 时挂起  
;   pendingHKL     - 挂起恢复用的独立副本，不被后续 ENTER 覆盖  
; ============================================================