# Conch: the bar, the widgets and a command line in one app

## Why

This app was a bar in place of Apple's Dock (Dockyard, until commit `650a492`), then a window full of widgets (Widgets Window). Both are good at what they do, and both show the same things. Conch is one app with both, and a third part: a command line over whatever you're doing. A conch is a shell, which is what it is around your Mac.

## The three parts

| Part | How you get to it | What it is |
|---|---|---|
| The bar | It's there | The last version of Dockyard: apps, cards, Trash, mini windows, windows that stop above it |
| The widgets | ⌥W | As they were |
| The command line | ⌥T | One line. Type, press Return, and what it says appears below. Esc puts it away |

Each has a switch in Settings. A part that's off doesn't run at all.

## Decisions

- **One set of data.** A card and a widget that show the same thing share one source, so nothing is asked for twice. A source runs while either of them needs it.
- **Settings carry over.** The hidden ID stays `app.dockyard.Dockyard` and the folder stays `Dockyard`, so accounts, tokens, permissions and the widgets' places are as you left them. The bar's own settings come from Dockyard's old file, which is only read, and go to `bar.json`.
- **Apple's Dock stays until you say so.** Conch never hides it by itself, not even if Dockyard did. While it's there, the bar sits above it. If you hide it, quitting Conch puts it back.
- **Commands run in your own shell**, zsh or bash, with your aliases and your PATH, in a real terminal session, so colours, questions and passwords work. The folder you're in carries over to the next command.
- **Whole-screen programs go to your terminal app.** `vim`, `ssh`, `top` and the like open there, in the same folder. Any other program that takes over the screen is stopped and offered to it.
- **Commands stay yours.** The last 200 are kept in a file only you can read. One that starts with a space isn't kept, as in zsh.

## Non-goals

- Replacing Terminal: no tabs, no splits, no scrolling back through old commands' output.
- Bars on more than one screen.

## Approaches

1. **Bring the bar back as it was and connect it to today's data.** Chosen. It worked, and people know it.
2. Draw the widgets themselves in the bar. They're made to be large, and most can't be read at 52 points.
3. Two apps that talk to each other. Twice the permissions, twice the updates, and each asks for the same data.
