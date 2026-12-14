on run args
    set destinationFolder to item 2 of args
    set screenshotName to item 3 of args
    tell application "System Events" to tell process "Connect IQ Device Simulator"
        set frontmost to true
        click menu item "Save Screen Capture" of menu 1 of menu bar item "File" of menu bar 1
        delay 0.5
        keystroke screenshotName
        keystroke "g" using {shift down, command down}
        delay 0.4
        keystroke destinationFolder
        key code 36
        delay 0.6
        key code 36
        delay 0.4
    end tell
end run
