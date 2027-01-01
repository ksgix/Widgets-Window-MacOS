<img src="docs/logo.png" width="128" alt="The app's icon: four white squares where two glossy balls almost touch">

# Conch

A shell for your Mac, in three parts:

- **The bar** holds your apps and live cards for the weather, music, tasks and more, along the bottom of the screen. It can take the place of Apple's Dock.
- **The widgets** are one shortcut away. Press **⌥W** and your screen goes out of focus while they come into focus on top of it. There are 101 of them, from weather, music and tasks to a real terminal, your portfolio, your next train and last night's scores. Put them where you like, or draw your own in the studio.
- **The command line** is one line over whatever you're doing. Press **⌥T**, type a command, and its answer appears below.

Use all three or only one: each has a switch in Settings, and a part that's off doesn't run.

A native macOS app in Swift and SwiftUI.

[![The trailer: ⌥W opens the widgets, light swells behind an album cover, widgets lean under the pointer, and a calendar page turns by its corner](docs/trailer.webp)](https://cdn.jsdelivr.net/gh/ksgix/Widgets-Window-MacOS@04a6440/docs/trailer.mp4)

[Watch the trailer with sound](https://cdn.jsdelivr.net/gh/ksgix/Widgets-Window-MacOS@04a6440/docs/trailer.mp4) (24 seconds). The widgets are the real app with made-up data. The desktop and the music were made for the film.

![The widget window over a blurred desktop: a live sky, a round clock, album art, tasks, a calendar page, habits, GitHub contributions, screen time, a battery filling up, Claude limits, and last night's sleep and today's heart rate from a Polar watch](docs/screenshot.png)

## The bar

![The bar: pinned apps, then cards for the weather, music, TickTick, reminders, GitHub, screen time and battery, and an app folder](docs/bar.png)

- **Apps.** Your apps are on the left, starting with the ones in Apple's Dock, then those that run without being pinned. Running ones have a dot, and ones that quit but left something running have a faded one. Drag to rearrange, drag one off the bar to remove it, right-click for its menu and its icon colour.
- **Cards.** Weather, Now Playing, TickTick, Reminders, GitHub, screen time and battery, and an app folder. Rest the pointer on one for its mini window, or click to keep that open. In the TickTick one you can tick off, change, add and delete tasks. They share their data and accounts with the widgets, so there's nothing to set up twice.
- **The Trash** is at the right end. Click it to open it, drop files on it to delete them, or a disk to eject it.
- **Windows stop above it.** One you resize, zoom or tile ends at the top of the bar, and one you drop on it snaps up onto it. This needs the Accessibility permission.
- **It gets out of the way** of full-screen windows, or whenever you're not at the bottom edge if you like that better.

Settings → Bar has its size, its cards and its apps.

### Apple's Dock

The bar sits above Apple's Dock until you switch on Settings → Bar → **Hide Apple's Dock while the bar is there**. macOS has no way to remove its Dock, so Conch does this:

1. It saves a copy of your Dock's settings to `~/Library/Application Support/Dockyard/com.apple.dock.backup.plist`, once, before its first change.
2. It sets the Dock to hide by itself, with a delay of 1000 seconds.
3. It makes the Dock small and moves it to the left edge, because Mission Control always shows it.

When you quit Conch, or switch this or the bar off, everything goes back to how it was. If the Dock ever stays away, choose **Bring Back Apple's Dock** in the menu bar, or run `./scripts/reset.sh --restore-dock`.

## The command line

![The command line over the desktop, with the coloured output of a command below it](docs/line.png)

- **⌥T** opens and closes it, in any app. **Esc** closes it too.
- **Drag** it to put it anywhere, on any screen. It opens there from then on. Double-click it to put it back.
- Commands run in your own shell, zsh or bash, with your aliases. `cd` carries over to the next one.
- While a program runs, what you type goes to it, so you can answer its questions. Passwords aren't shown. **⌃C** stops it. If you close the line it goes on, and is there when you come back.
- **↑** and **↓** go through your last 200 commands, and **Tab** completes file names. A command that starts with a space isn't kept.
- Programs that need a whole window, such as `vim`, `ssh` or `top`, open in your terminal app, in the same folder. **⌘Return** sends any other command there too. For a session that stays open there is also the [terminal widget](#the-terminal-widget).

## The widgets

- **⌥W** shows and hides the widgets, in any app. You can choose another shortcut in Settings → General.
- **Esc**, or a click on an empty spot, also hides them. So does anything else that takes the keyboard, such as Spotlight.
- **⌘R** refreshes every widget at once.
- They open on the screen your pointer is on. The app you were in stays active, so you can carry on typing when they close.
- A widget leans under the pointer and catches a soft light there, and each one answers in its own way: clouds make way, the clock's marks reach out, the album cover shifts as if it lay deeper than its buttons, the calendar page lifts its corners, the battery sloshes, and a dot on your heart rate beats as fast as your heart did at that moment. Point at a GitHub square to see that day's count, or at screen time to see each app's time. With Reduce Motion on, nothing moves.
- Click a widget's title to open the app behind it.
- The menu bar icon opens them too, and has the Widget Studio and Settings.

### Making it yours

Press **⌘E** while the widgets are open, or click the small sliders at the bottom.

- **Drag** a widget to move it. The others make way. Drag its lower right corner to resize it.
- **Click** it for its options: which city, which app the data comes from, colours, and so on. Right-click it to duplicate it or to move it to another page.
- **Text size** is in every widget's options, from 70% to 140%. A widget in a small box keeps its text readable by itself.
- **Nice layout** puts a full page in order: no holes, shared edges, the shape of your screen. It changes sizes a little and keeps widgets near where they were. Click it again for another way.
- The **cross** removes it, as does the Delete key. **⌘Z** and **⇧⌘Z** undo and redo.
- **Add widget** opens the gallery, where you can search for a widget or an app.
- **Pages** hold different sets, for example one for work and one for home. The arrow keys turn them.

Settings → Layout does the same in a small copy of your screen. Settings → General has how dark it gets behind the widgets, how large they are and how they appear.

## All the widgets

| Group | Widgets |
|---|---|
| Time | Clock, world clocks, sweeping clock, flip clock, word clock, focus timer, countdown, the year in dots, month |
| Sky and weather | Weather with a moving sky, next 24 hours, air quality, sun path, moon, space station, earthquakes, disasters (fires, storms, floods, volcanoes, tsunamis, tornadoes), rocket launches |
| Music | Music with a [moving cover](#moving-covers), a record player, now playing |
| Health | Your day (sleep, heart rate, workouts, steps), training week, sleep, weight, water, breathe |
| Tasks | Tasks, calendar and reminders, habits, agenda, new mail, notes, flashcards |
| Your Mac | Screen time, battery, processor, memory, network, disk, busiest apps, device batteries, uptime, volume, apps, shortcuts, recent files, calculator, home |
| Code and work | [Terminal](#the-terminal-widget), GitHub, a repository, [Claude limits](#claude-limits), coding time, npm downloads, is it down?, builds, Vercel, Sentry, website visitors, Docker containers, Slack mentions, tracked time |
| Money | [Portfolio](#portfolio), candles, market map, fear and greed, crypto, currency, shares |
| News | World events (wars, elections, holidays, festivals, championships and more on a map), news (newspapers, Kagi News on about 200 topics, or any RSS feed), Hacker News, on this day |
| Social and video | YouTube, Twitch, Bluesky, Mastodon, Lemmy, Discord, Stack Overflow |
| Books, films and shows | Bookshelf, film diary, continue watching, next episodes, podcasts |
| Travel | Flight, departures, planes overhead |
| Games and sport | Scores, Formula 1, chess, Steam |
| Pictures and fun | Note, photo frame, scene, picture of the day, xkcd, dogs and cats, a thought, Hue lights |

Most of them need nothing from you. The public data comes from open services such as Open-Meteo, Wikimedia, the US Geological Survey and ESPN, and is asked for only while the widget is on screen.

![A first sheet of widgets: weather, clocks, music, a Polar day, tasks, a calendar, habits, GitHub, the year in dots, a focus timer, processor, network, disk and more](docs/widgets-1.jpg)

![A second sheet: recent files, an agenda, a note, air quality, currency, Hacker News, the space station on a map, a rocket launch, shares, news, scores and Formula 1](docs/widgets-2.jpg)

![A third sheet: notes, tracked time, flashcards, a calculator, YouTube, a market map, films, books, Twitch, a portfolio, candles, Mastodon, builds and containers, all with made-up data](docs/widgets-3.jpg)

### The terminal widget

A real terminal, in your own shell. `ssh`, `python3`, `vim`, `tmux` and `top` all work in it, and you can have several.

- **It goes on while the widgets are closed.** Press ⌥W, do something else, press ⌥W again: `ssh` is still connected, and you can type on without a click.
- It ends when you remove the widget, switch the widgets off or quit Conch. After `exit`, Return starts it again.
- **Click it** to type in it. **Esc** then goes to the program, so close the widgets with **⌥W**. **⌘K** clears it, **⌘C** and **⌘V** copy and paste, and a ⌘ click opens a web address.
- **Drag it by its top bar** to move it. The other widgets make way, as with ⌘E.
- In its options you choose the folder it starts in, and something it types first, such as `ssh me@server`. If your prompt shows empty boxes, give the name of the font it was made for.
- `top` stays blank in a narrow window with fewer than 10 lines, in every terminal. Make the widget a little higher for it.

### Where the data comes from

Some widgets can read from several apps. Choose one in the widget's options.

| Widget | Can come from |
|---|---|
| Music, record player, now playing | Spotify, Apple Music, or whichever of the two plays. Tidal, Deezer, YouTube Music and others through Last.fm or ListenBrainz |
| Tasks | TickTick, Apple Reminders, Things, OmniFocus, Todoist, Notion, Linear, Jira, Asana, ClickUp, GitHub, GitLab |
| Your day, training week, sleep | [Polar](#connecting-polar), Oura, WHOOP, Withings, Apple Health. Garmin, Suunto, COROS and Wahoo through [Intervals.icu](https://intervals.icu). Strava for workouts only |
| Weight | Withings, Intervals.icu |
| Portfolio | Trading 212, Interactive Brokers, Capital.com, Alpaca, Coinbase, Kraken, Binance, Bybit |
| Notes | Apple Notes, or a folder of Markdown files such as an Obsidian vault |
| Continue watching | Plex, Jellyfin |
| Bookshelf, film diary | Open Library or titles you type, Letterboxd |
| Builds | GitHub Actions, GitLab |
| A thought | ZenQuotes, or your own highlights from Readwise |

Tasks from TickTick, Apple Reminders and Todoist can be changed in the widget: point at one, click the pencil, then type and pick a flag for how urgent it is. Return saves, Esc leaves it as it was.

![The Disasters widget: a dotted map of the world with storms, fires, floods, volcanoes, a tornado and earthquakes, all made up](docs/disasters.png)

Click an event in **Disasters** to fly there: coastlines and borders come into view, with a storm's winds and track, or the ground a fire or flood covers. Click beside it to go back.

**World events** needs no upkeep: everything in it is live or worked out for any year. Wars and elections come from Wikipedia, protests, championships and awards from Wikidata, holidays from Nager.Date, outbreaks from the World Health Organization, launches from The Space Devs, races from Jolpica. Festivals, big races and religious days follow rules, such as "the last Wednesday of August", that gave the right days in every past year they were tried on. An organiser can still choose other days, and religious days can differ by one from place to place. Conflicts are marked on a country, not on a front line, and Wikipedia can be late or disputed.

**Disasters** is for seeing what happens in the world, not for your safety: the data can be late or incomplete, so follow your local authorities. Fires, storms and floods come from GDACS (the UN and the EU), volcanoes from NASA, earthquakes from the US Geological Survey. Tsunami alerts cover the Pacific, the Caribbean and North America, and tornado warnings only the US. Droughts are off until you turn them on in the options. Solar storms show in the corner when there is one or one is expected, from the US space weather center.

Accounts are set up in Settings → Accounts. Each one says where to get what it asks for. A few things to know:

- **Garmin** gives no data to personal apps. Intervals.icu does, for free, once you connect your Garmin account there.
- **Apple Health** isn't on the Mac. The iPhone app Health Auto Export can save it to iCloud Drive, and the widgets read that file.
- **Strava** has asked for a paid subscription for its API since June 2026.
- **Last.fm and ListenBrainz** only tell what's playing, so there are no buttons to skip or pause.
- For streamed **Apple Music** songs, Apple's app often has no cover to give. Conch then asks Apple's iTunes Search for it, with the song's title and artist.
- **Shares** need a free key from Twelve Data.
- **Mail, Notes, Things and OmniFocus** are read from the app on your Mac, so the app has to be running. macOS asks you once for each.
- **Hue lights**: press the button on the bridge, then Pair in Settings → Accounts.

### Portfolio

The portfolio widget shows what your account is worth, how it moved and what you hold. It only reads: there is no code in Conch that places an order or moves money. Create a key that can only read, and leave trading and withdrawals off. **Capital.com** has no read-only keys, so its key could also trade if someone else got it; you can pause it in Capital.com. For its open trades the widget shows the margin, not the full size, and a switch on the widget shows the live or the demo account, with the same key. An option hides the amounts and leaves the percentages. The money widgets show numbers, not advice.

## The studio

Menu bar icon → Widget Studio, or Settings → Studio. Start from a template or from nothing.

![The studio: layers on the left, three gauges on the canvas with one label selected, and its settings on the right](docs/studio.jpg)

- **Layers**: text, shapes, symbols, pictures, charts, gauges, lists, moving particles and more. Move, resize, turn and align them on the canvas, with snapping and undo.
- **Live values**: write `{battery.level}%` or `{time|HH:mm}` in a text, or use a value for a ring, a colour or a chart. A menu lists everything macOS can tell: time, battery, processor, memory, network, disks, music, calendar, reminders, screen time.
- **Formulas** such as `if(battery.level < 20, "Plug in", "Fine")`, and rules that change a layer when something is true.
- **Motion**: spin, float, pulse, swing and others, entrances, and answers to the pointer.
- **Clicks** can open an app or a page, play the next song, change the volume, say a text, run a Shortcut or run a command.
- **Settings of its own**, so one design can be on the board twice and look different.

Try it runs the widget for real inside the studio. Share saves it as a `.widget` file that others can open. A widget from a file that could start something on your Mac shows what it would run, and doesn't run any of it until you allow it.

### Moving covers

The cover fills the widget. When the bass hits, it comes a little towards you, and light in its own colours swells behind it, past the widget's edges. Between hits it's still.

To hear the bass, Conch listens to what Spotify plays. macOS asks you once to allow System Audio Recording. Conch listens to Spotify only, and only while the widgets are open and music plays. It measures how strong the bass is, and doesn't save or send any sound. This needs macOS 14.2 or later.

The cover stays still if you don't allow that, if Spotify plays on another device, or with Reduce Motion on. You can also switch it off in the widget's options.

### Connecting Polar

Polar gives data only to registered API clients, so you create your own. It's free and takes a few minutes.

1. Sign in at [admin.polaraccesslink.com](https://admin.polaraccesslink.com) with your Polar Flow account and create a client. Use `http://localhost:8723/callback` as the redirect URL, and switch on Daily activity data and Exercise data.
2. Copy its Client ID and Client Secret into Settings → Accounts → Polar, and click Connect Polar.
3. Allow access on the Polar page that opens in your browser.

Conch only reads from Polar. Polar shares only the workouts you sync after connecting, so earlier ones don't show up. No Polar watch? Choose another app in the widget's options, or remove it.

### Claude limits

Claude Code knows how much of your limits is used, in the terminal and in the desktop app. The widget's Add it button copies a small add-on to `~/.claude/skills/dockyard-usage`, and Claude Code loads it in every session you start after that. The add-on writes the two percentages and reset times to a file on your Mac, and Conch reads the file. Conch never uses your Claude sign-in.

When the numbers are more than five minutes old as you open the window, or when you press ⌘R, Conch runs Claude Code's own `/usage` command in the background. That takes about a second, uses none of your limits, and includes what you used elsewhere, such as on claude.ai. If it doesn't work, the widget says how old its numbers are. You need a Claude plan with these limits, such as Pro or Max. To remove the add-on, delete its folder.

## Light on resources

- The widgets' window is created when you open it and destroyed when you close it. Each widget is built at its turn in the opening animation, not before.
- Only the widgets on the open page work. Each one starts what it needs, such as a reading of the processor or a web feed, and that stops when you turn the page, remove the widget or choose another source. A widget you haven't placed costs nothing.
- While it's closed, only what the bar's cards show is still read, and nothing at all if the bar is off, except app switches and the screen going to sleep, which it needs to count screen time if you have that somewhere.
- The bar's sky, music bars and long titles move only while the pointer is near, and stop when nobody can see them. What a card and a widget both show is fetched once.
- The command line's window and its shell exist only while you use them.
- While it's open, macOS's own compositor moves the sky, the battery, the music bars, and the numbers that change every second. Conch itself wakes once a second.
- The moving cover is animated by macOS itself, one short animation for each bass hit. With music playing, version 1.0's widgets together took about 1% of one processor core on an M4 Pro. When you pause or close the window, Conch stops listening.
- With Reduce Motion on, the widgets fade in and stay still.

## Requirements

- macOS 14 Sonoma or later
- An Apple silicon or Intel Mac
- Only to build it yourself: Xcode 26 (Xcode 16 is too old for it)

## Install

1. Download the zip from the [latest release](https://github.com/ksgix/Widgets-Window-MacOS/releases/latest), open it, and move Conch to your Applications folder.
2. Open it. macOS says it can't check the app, because it isn't notarized by Apple (that needs a paid developer account). Close that message.
3. Go to System Settings → Privacy & Security, scroll down, and click Open Anyway next to Conch. You only do this once per version.
4. Press **⌥W**.

After you install a newer version, macOS may ask for the permissions and for your saved tokens again.

If you'd rather not open an app that Apple hasn't checked, build it yourself:

## Build it yourself

```bash
./scripts/build-app.sh --install
```

This builds `build/Conch.app` and copies it to `/Applications`. The copy in `/Applications` is the one you need for Open Conch at login. To build only the app, leave out `--install` and open `build/Conch.app` directly.

The script signs the app with your Apple Development identity if you have one. That way macOS remembers Conch's permissions across rebuilds.

Conch asks for a permission only when a widget first needs it: Automation, to show and control Spotify or Apple Music, System Audio Recording, to hear the bass in what Spotify plays, Reminders, Calendars for the agenda, Automation again for Mail, Notes, Things and OmniFocus, and the local network for Home Assistant, Hue, Plex and Jellyfin. The bar asks for Accessibility, to keep windows above it, and for Automation to empty the Trash. The shortcuts need none. Tokens are kept in your login Keychain.

## Coming from Dockyard or Widgets Window

Conch is both of them in one app. Dockyard was a bar in place of Apple's Dock, and Widgets Window was the widgets. The first name is still in the app's ID, its Keychain items and its data folder, so your settings, accounts and permissions carry over.

- The bar starts with Dockyard's apps, cards and size, if you had it. Apple's Dock stays until you ask for it to go.
- The widgets are where you left them.
- `./scripts/build-app.sh --install` takes away the older app. If you installed one from a download, delete it yourself: two copies would share one set of settings.

To remove every trace of Conch, run `./scripts/reset.sh --everything`. It removes the settings, Keychain tokens, permissions, the login item and the app, and asks before deleting anything.

## Sandbox mode

You can try Conch apart from your own settings:

```bash
./scripts/build-app.sh --sandbox
open "build/Conch Sandbox.app"
```

The sandbox build is a separate app (`app.dockyard.Dockyard.sandbox`). It keeps its settings and tokens in `~/Library/Application Support/Dockyard-Sandbox` instead of the normal folder and your Keychain, leaves Apple's Dock and your windows alone, and can't open at login. To wipe it completely, run `./scripts/reset.sh`.

The sandbox still uses your real accounts. If you complete a TickTick habit or a reminder there, it's completed for real.

## Development

```bash
swift build && .build/debug/Conch --open
```

| Flag | Does |
|---|---|
| `--open` | Shows the widgets at launch |
| `--demo` | Fills every widget with made-up data. It saves no settings and reads none of your accounts |
| `--snapshot out.png [1728x1117]` | Draws the window to a picture without showing it, then quits. The screenshot above is `--demo --snapshot` |
| `--show <what>` | With `--snapshot`: `edit`, `add`, `options:<widget>`, `settings:<page>`, `studio:home`, `studio:<template>`, a group of the gallery such as `group:Music`, `bar`, `card:<kind>` for a mini window, or `line:<command>`, which really runs the command |
| `--set <widget>.<option>=<value>` | With `--snapshot`: another choice in a widget's options, such as `tasks.from=linear`. `*` is every widget: `*.textsize=130` |
| `--check` | Debug builds: tries every widget with every choice at three sizes, the studio, the settings, the bar, the command line and the readers for each service |
| `--plain-icons` | With `--check`: a symbol instead of each app's icon, as GitHub's build machines can't draw those |
| `--drive [folder]` | Debug builds: uses the window and the studio with mouse and key events. It takes over the screen, so run it in a virtual machine |
| `--idle [widget…]` | Debug builds: how much of the processor each widget takes at rest. Without names it needs `--demo` before it |
| `--sky <name>`, `--night` | With `--demo`: another sky in the weather widget (`clear`, `partly`, `cloudy`, `fog`, `drizzle`, `rain`, `snow`, `storm`) |
| `--sky-snapshot out.png` | Renders every weather sky to one sheet, at the widget's real size |
| `--fake-battery <percent>` | Shows the battery as if it were at that level, on battery power |
| `--ticktick-check` | Prints the HTTP status of the TickTick calls and how many tasks came back (never the token or task names) |

### Layout

```
Sources/Conch/
  App/          entry point, the three parts, shortcuts, menu bar item, debug flags
  Bar/          the bar: its window, apps, dragging, mini windows, Trash, windows that stop above it
  Bar/Cards/    one file per card
  Line/         the command line: the shell session, reading its output, the window
  Board/        the window, its opening animation, editing, the gallery and the first widgets
  Widgets/      the other widgets, by theme, and Kit: rings, charts and loops they share
  Studio/       making your own: designs, formulas, motion, the canvas and the inspector
  Data/         one file per data source, and Stores, which runs them while something shows them
  Config/       settings, Keychain, accounts and sign-in, hiding Apple's Dock and putting it back
  Settings/     settings window
  Support/      made-up data for --demo, checks
claude-code/          the Claude Code add-on for the Claude widget
Sources/DockTile/     prototype: live Dock-icon tiles (clock, CPU)
Sources/DockOverlay/  prototype: wide widgets floated over spacer slots in Apple's real Dock
lab/                  Dock Lab scripts for the VM
scripts/              build, reset and VM helpers
```

### Adding a widget

A widget is one entry in a list:

```swift
WidgetSpec("moon", "Moon", "moonphase.waxing.gibbous", .weather, "Tonight's moon", size: (2, 2), least: (2, 2), most: (5, 5),
           options: [.toggle("names", "Show its name")]) { ctx in MoonTile(names: ctx.options.on("names")) }
```

1. Add it to one of the lists in `Widgets/`, with its sizes in cells and its options. The gallery, the options form and Settings pick it up from there.
2. If it needs data, write a `Feed`: one `load()` that fetches, and one `fill()` with made-up data for the gallery and `--demo`. Name it under `sources`, so it runs only while the widget is on screen.
3. Draw it. Sizes are in points times `@Environment(\.unit)`, rounded corners times `\.edge`, and `Widgets/Kit.swift` has what most widgets need.
4. Run `--check`.

## Dock Lab: experiments with Apple's real Dock, in a VM

`lab/` holds earlier experiments that change Apple's own Dock. The app doesn't use them. They're meant to run in a throwaway macOS virtual machine, so your Mac's Dock is never touched.

**VM setup (once).**

1. Install [UTM](https://mac.getutm.app). Create a macOS VM with Apple Virtualization, using Apple's restore image (IPSW) from Apple's own servers.
2. In the VM's settings, share this project's `.vm/share` folder. `.vm/` is gitignored.
3. Inside the VM, open Terminal and keep this running:

   ```bash
   bash "/Volumes/My Shared Files/share/agent.sh"
   ```

The agent runs the commands the Mac drops into the shared folder and writes their output back. It uses no network, SSH or passwords. Stop it with Ctrl-C.

**Driving it from the Mac.**

```bash
./scripts/vm.sh run 'defaults read com.apple.dock tilesize'   # run in the VM, print the output
./scripts/vm.sh push lab/dock-tweaks.sh                       # copy into the VM's share/files/
```

**Dock tweaks** (`lab/dock-tweaks.sh`, run inside the VM). The first run saves the original Dock settings, and `restore` puts them back.

| Command | Effect |
|---|---|
| `spacers` | small and wide spacer tiles between apps |
| `hidden` | translucent hidden apps, no recents, no launch bounce |
| `fast` | instant auto-hide |
| `look <px>` | icon size with magnification |
| `side left\|bottom\|right` | Dock position |
| `running-only` | show only running apps |
| `suck` | "suck" minimise effect, minimise into the app icon |
| `add <path.app>` / `list` | pin an app / print pinned items |
| `restore` | original Dock back |

```bash
./scripts/vm.sh push lab/dock-tweaks.sh
./scripts/vm.sh run 'bash files/dock-tweaks.sh spacers'
./scripts/vm.sh run 'bash files/dock-tweaks.sh restore'
```

**Live Dock tiles** (`Sources/DockTile`). These are small apps whose icon in the real Dock is a live widget: a clock, or CPU usage with a graph. Each one redraws `NSApp.dockTile`. Right-click the icon for its menu, or click it for a detail panel.

```bash
./scripts/build-tiles.sh                       # build/tiles/Clock Tile.app, CPU Tile.app
./scripts/vm.sh push "build/tiles/Clock Tile.app"
./scripts/vm.sh run 'cp -R "files/Clock Tile.app" ~/Applications/ && open ~/Applications/"Clock Tile.app"'
```

**Widgets in the real Dock** (`Sources/DockOverlay`, prototype). Apple's Dock keeps every item icon-sized, and floating widgets can't be dragged or removed like Dock items. The widgets' data models started here and now live in `Sources/Conch/Data`.

Dock icons are always square, so this prototype cheats:

1. `dock-tweaks.sh widgets` adds a block of spacer tiles after your apps, with a small spacer on each side.
2. Dock Overlay finds the block through the Dock's accessibility tree. It floats the widgets over it, at the same height and baseline as the icons.
3. It draws a separator line over each small spacer, so the widgets sit in a section of their own: `apps | widgets | running apps · Downloads · Trash`.

```bash
./scripts/build-tiles.sh
./scripts/vm.sh push lab/dock-tweaks.sh && ./scripts/vm.sh push "build/tiles/Dock Overlay.app"
./scripts/vm.sh run 'bash files/dock-tweaks.sh widgets 19'
./scripts/vm.sh run 'nohup "files/Dock Overlay.app/Contents/MacOS/DockOverlay" >/dev/null 2>&1 &'
```

Choose the widgets and their order with `defaults write app.dockyard.tile.overlay widgets -array nowplaying weather github ticktick folder reminders screentime`. To change a widget's width, add `:<icons>`, for example `weather:2`. Folders are 1 icon wide by default and the rest are 3. Make the block in `dock-tweaks.sh widgets <n>` match the total width.

Dock Overlay needs the Accessibility permission. It falls behind while the Dock magnifies, and only supports a Dock at the bottom of the screen.

## Thanks

The public data comes from others who share it: [Open-Meteo](https://open-meteo.com), Wikimedia, USGS, [TVmaze](https://www.tvmaze.com) (CC BY-SA), [Open Library](https://openlibrary.org), [ZenQuotes](https://zenquotes.io), [Transitous](https://transitous.org/sources/) and OpenStreetMap contributors for departures, [adsb.lol](https://adsb.lol) and [adsbdb](https://www.adsbdb.com) for flights, [CoinGecko](https://www.coingecko.com), [alternative.me](https://alternative.me/crypto/fear-and-greed-index/) and Coinbase for crypto, and [Kagi News](https://news.kagi.com) ([CC BY-NC](https://creativecommons.org/licenses/by-nc/4.0/), not for business). The terminal widget is drawn by [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm) (MIT). Conch isn't affiliated with any of the services it shows.

## Contributing

Everyone is welcome to add new widgets: a pomodoro timer, system stats, your own team's dashboard. [Adding a widget](#adding-a-widget) shows the four steps, and the ones in `Sources/Conch/Widgets` are small examples to copy from.

Open a pull request with your widget, or an issue if you have an idea but not the code.

## License

[MIT](LICENSE)
