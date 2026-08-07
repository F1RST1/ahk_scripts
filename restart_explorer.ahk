#Requires AutoHotkey v2.0

!F5:: {
    ; Close every Explorer process
    ProcessClose("explorer.exe")

    ; Wait up to 5 seconds until Explorer is really gone
    if !ProcessWaitClose("explorer.exe", 5) {
        MsgBox "explorer.exe did not exit completely."
        return
    }

    ; Start Explorer only after the old process has exited
    Run(A_WinDir "\explorer.exe")
}