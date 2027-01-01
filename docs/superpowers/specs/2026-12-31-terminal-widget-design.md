# A terminal widget

## Why

The command line (⌥T) is for one command at a time. A session that stays open, such as `ssh`, `python3` or `vim`, had to go to the Terminal app. A widget has room for it, and makes the widgets and the shell one thing.

## What you get

- **A real terminal in a widget**, in your own shell. You can have several.
- **It goes on while the widgets are closed.** ⌥W away and back, and `ssh` is still connected. It ends when you type `exit`, remove the widget, switch the widgets off or quit Conch.
- Click it to type. If you were typing in it when the widgets closed, it has the keyboard when they open again.
- Its options: the folder it starts in, something to type first (`ssh me@server`), and a font.
- When it ends, it says so, and Return starts it again.

## Decisions

- **SwiftTerm draws it**, an open-source terminal under the MIT licence. Writing a terminal that's right for `vim` and `tmux` takes years. Its code is in this repository, in `Vendor/SwiftTerm`: as a package it needs an extra download to build with Xcode 27, and Conch uses only a part of it.
- **Conch starts the shell itself**, in the same way as the command line does, so both behave the same.
- **Esc goes to the program**, as `vim` needs it. ⌥W always closes the widgets, and Esc does too when no terminal has the keyboard.
- **⌥ writes signs**, as in Terminal. On many keyboards @ and { need it.
- **A program can't touch the clipboard**, and only web and mail addresses open, on a ⌘ click. It can be running on a server that isn't yours.
- **The gallery shows a drawing.** Looking at a widget must not start a shell.
- **Quitting from the menu asks first** if a program still runs. Logging out doesn't wait for an answer.

## Non-goals

- Tabs, splits, themes. Add another widget instead.
- Keeping sessions after Conch quits. `tmux` does that.

## Approaches

1. **SwiftTerm.** Chosen, for the reason above.
2. Grow the command line's own reader into a full terminal. Small now, and right to stay small.
3. Show Terminal's windows inside the widgets. macOS has no way to do that.
