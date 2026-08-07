#Requires AutoHotkey v2.0

!F5:: {
    ; Stop the Windows Explorer shell and wait until it exits
    RunWait(
        A_ComSpec ' /c taskkill.exe /F /IM explorer.exe',
        ,
        'Hide'
    )

    ; Restart the Explorer shell
    Run(
        A_ComSpec ' /c start "" explorer.exe',
        ,
        'Hide'
    )
}
