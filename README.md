<div align="center">

<img src="docs/images/icon.png" width="128" alt="Harbor icon: a paper boat">

# Harbor

**A lightweight, native take on Orca: many Claude Code and Codex sessions in one macOS terminal.**

English · [한국어](README.ko.md)

**[⬇ Download Harbor for Mac](https://github.com/Yusang-park/harbor/releases/latest/download/Harbor.zip)**

Apple silicon · macOS 14 or later

</div>

![Harbor running five agent sessions in one tab, with waiting sessions at the bottom](docs/images/en/sessions.png)

Harbor does the job of Orca without Electron or a web view. It is Swift and AppKit around [Ghostty](https://ghostty.org)'s terminal engine, and at idle it uses about 130 MB of memory and 1% CPU. Sessions run on a private tmux server, so they keep running when Harbor quits or the Mac restarts.

It is made for one person running a dozen agents at once. Sessions sort into project tabs, finished replies wait at the bottom of the window, and dictation runs on the Mac without an API.

## Install

1. [Download `Harbor.zip`](https://github.com/Yusang-park/harbor/releases/latest/download/Harbor.zip), unzip it and move `Harbor.app` to Applications.
2. The app is not notarized, so open it the first time by right-clicking `Harbor.app` and choosing Open, or run `xattr -dr com.apple.quarantine /Applications/Harbor.app`.
3. For dictation, run `scripts/setup-voice.sh` from this repository once.

## Contents

- [Install](#install)
- [Sessions](#sessions)
- [Waiting sessions](#waiting-sessions)
- [New session window](#new-session-window)
- [Files, web pages and phones](#files-web-pages-and-phones)
- [Sidebar](#sidebar)
- [Dictation and translation](#dictation-and-translation)
- [Settings and shortcuts](#settings-and-shortcuts)
- [Build](#build)
- [How it works](#how-it-works)

## Sessions

Sessions fill the window. The sidebar on the left holds todos, automations and long-term sessions, and Claude and Codex usage is shown at the top right.

- **Columns that share the width.** One session fills the tab, and each new one adds a column, up to five, all of equal width. `⇧⌘D` cuts a column in two, so a tab holds up to ten sessions. When a session closes, the rest widen to fill the space.
- **A tab for each project.** When Claude Code or Codex starts in a session, the session moves to its project's tab, and a full tab gets a second one for the same project. The number of sessions per tab is set in Settings.
- **Arranged by hand, as in Ghostty.** A handle appears at the top of a session when the pointer is near. Dragged onto another session, the place it will go turns blue: over the left or right half it goes in a column before or after that session, and over the top or bottom of that session's terminal it shares its column. Dropped on a tab it moves there, and dropped on "+ New tab" it gets a tab of its own. Tabs are reordered the same way, and a double-click on a session title or a tab renames it. The session with the cursor has a blue border.
- **Restored after a restart.** Tabs, positions and running Claude Code or Codex conversations come back. Each conversation reopens when its tab is first shown.
- **Several Claude accounts.** Settings list every Claude login on the Mac, and the chosen account runs new sessions, translation, automations and the usage meter through its own `CLAUDE_CONFIG_DIR`. Open sessions keep the account they started with. "Add account" opens a new session to sign in, and accounts from Orca are imported on first launch.
- **Ghostty's look.** Font, size, theme colors and terminal keys all come from your Ghostty config, so sessions look as they do in Ghostty.

## Waiting sessions

![A finished session opened as a panel above the tab](docs/images/en/waiting.png)

Sessions that have finished or need an answer wait in a bar at the bottom, marked by color: red needs an answer, green has finished and blue is an automation report. `⌘J` opens the next one and `⌥1`–`⌥9` open one by number. A waiting session opens in a panel above the current tab, where it can be answered, dismissed with `⌘D`, closed with `⌘W` or followed to its tab with `⌘Enter`. The right end of the bar shows the automation running now or the next one today.

Every control can be reached by keyboard. `⌘⇧` and an arrow move between sessions, as in Ghostty. Past the top session they reach the tab row, where `Enter` opens a tab, `R` renames it and `Delete` closes it. Past the bottom one they reach the waiting bar, where `Enter` opens the item under the cursor and `Delete` dismisses it; past its last item is the automation cell. `⌃⌘←` and `⌃⌘→` move the focused session to the previous or next tab. Right-click menus list each item's key.

## New session window

![The new session window with a message, a pasted image, a folder and an agent](docs/images/en/new-session.png)

`⌃Space` opens it anywhere in Harbor, and so does clicking an empty slot. The window takes the first message and images pasted with `⌃V`, and `Tab` moves on to the folder and the agent: Claude Code, Codex or a plain terminal.

## Files, web pages and phones

![An image path clicked in a session, shown beside the sessions](docs/images/en/preview.png)

The pane on the right of a session shows one of three things. `⌘⇧→` moves into it, `⌘⇧←` back to the session, and `Esc` closes it.

- **Files.** Clicking a file path opens the file. Text of any kind, code and Markdown included, opens for editing; images, PDFs and text over 2 MB show in Quick Look.
  - `⌘S` saves, `⌘F` finds, and `Tab` and `⇧Tab` indent the way the file already does. The backquote is typed as a letter here instead of starting dictation.
  - A dot before the name marks edits that are not saved. Closing the file or quitting Harbor asks about them. A file that leaves the screen with its session, or for another file, keeps them until it is opened again.
  - What an agent writes to the open file shows within a second. If the file changed while you were editing it, saving asks before replacing anything.
  - Paths can be absolute, start with `~/` or be relative to the session's folder, and may end in `:line`. Programs and other binaries are not opened. A path the agent cut short with "…", or one whose file no longer exists, is copied on click. `⌘O` shows the file in Finder.
- **Web pages.** Clicking a web address opens the page in the same pane: `https://…`, `localhost:3000`, or a bare domain such as `example.com`, even with a Korean particle after it. Middle-clicking an address, or a link in the page, opens it in the browser instead. `⌘R` reloads the page and `⌘O` opens it in the browser.
- **Phones.** `⌘I` shows a running iOS Simulator or Android emulator. Clicks and drags become touches, scrolling drags a finger, and a drag up from the bottom edge goes home. Typing goes to the device by the place of each key, so an iPhone's own keyboard language decides the letters; `⌘A`, `⌘C`, `⌘V`, `⌘X` and `⌘Z` work on the text there. Tabs above the screen list every running iOS Simulator and every Android emulator on the Mac, dim while off; `⌘⇧←` and `⌘⇧→` move between them, and picking an emulator that is off starts it without a window. `⌘W` turns off the phone that is shown and no other: the pane goes on to the next running one, and closes after the last.
  - iOS frames come from the simulator's own screen surface through Xcode's private CoreSimulator and SimulatorKit frameworks, so a new Xcode may need changes. The GPU draws them from there, away from the main thread. A phone that folds shows the screen that is lit.
  - Android frames come from the emulator's gRPC control service through a small Python bridge, and need a Python environment with `grpcio` and `grpcio-tools` at `~/Library/Application Support/Harbor/android/.venv`. An emulator started elsewhere without `-grpc` cannot be shown: turn it off with `⌘W` and Harbor starts it again with the port.

## Sidebar

`F1` opens the todos, `F2` the automations and `F3` the long-term sessions; the same key closes the sidebar again, and `⌘B` shows or hides it. With the sidebar open, `⌘⇧↑` from the first row reaches its tab row, where `⌘⇧←` and `⌘⇧→` move between tabs and `Enter` or `⌘⇧↓` goes back to the list.

### Todos

Harbor keeps its own todo list on the Mac, in the order to work through: work in progress first, then by day. `Space` completes a todo, `P` marks it in progress, `Enter` edits it, `S` starts a session from it and `A` hands it to an automation.

![Adding a todo with ⌘N: text, project and a day](docs/images/en/quick-todo.png)

`⌘N` adds a todo from anywhere, with text, dictation or pasted images, a project and an optional day such as `12/24`, `2027-02-03`, `오늘` (today) or `내일` (tomorrow).

### Automations

An automation runs `claude -p` in its folder at a set time, either on chosen weekdays or once on a given day. It runs in the background and only reads, searches the web and reports: it never changes files, publishes or sends anything. The first line of a report is its result, and new reports appear among the waiting sessions. It has no shell or file editing, even when your Claude settings allow them, so it cannot run `git` or other commands. A one-time automation leaves the list the day after its report is read.

`Enter` continues a run's conversation in a new session, `R` runs an automation now, `N` adds one, `E` edits it and `Delete` removes it. A run missed while the Mac was asleep happens once when it wakes.

An agent in a session can add one too, and it joins the list of the Harbor that is running:

```sh
ln -s ~/Applications/Harbor.app/Contents/MacOS/Harbor ~/.local/bin/harbor   # once
harbor automation add --name "Search check" --time 10:00 --day 2027-01-28 "Search for example.com and report its rank."
```

`--weekdays mon,thu` repeats it on those days, and without a day it runs every day. `--group` and `--folder` are optional; the folder is the current one.

### Long-term sessions

For work that runs for days, `⌘L` moves a session from its tab to the long-term list. It keeps running and still appears among the waiting sessions. `Enter` opens it in a panel, and `⌘L` moves it back to a tab.

## Dictation and translation

- **Dictation, `` ` `` in any app.** A chime and a badge at the bottom of the screen mark the start, and `` ` `` again ends it. The session that has the cursor when speaking starts turns green and receives the text, even if the cursor moves on. The words appear in the session as they are spoken, are corrected when speaking ends, and are erased if `Esc` cancels. [Qwen3-ASR 1.7B](https://huggingface.co/mlx-community/Qwen3-ASR-1.7B-8bit) runs on the Mac through MLX, so no audio leaves it. The model (about 2.5 GB) loads when speaking starts and is unloaded after 20 minutes without use, unless Settings keep it loaded. While a Harbor window is open, the text goes into its text field.
- **Translate or rewrite, `⇧Tab`.** Selected text goes to Claude Code (Sonnet by default) to be translated or rewritten. macOS's built-in translation is never used.

## Settings and shortcuts

![The settings screen with accounts, the model, dictation and shortcuts](docs/images/en/settings.png)

`⌘,` opens Settings. Every shortcut can be changed there, along with the Claude account, the screen language (English or 한국어), the translation model, dictation and the number of sessions per tab. The language follows the Mac's on first launch.

| Action | Default |
| --- | --- |
| New session | `⌃Space` |
| Close session | `⌘W` |
| Cut in two | `⇧⌘D` |
| Move to long-term / back | `⌘L` |
| Move between slots | `⇧⌘←` `⇧⌘→` `⇧⌘↑` `⇧⌘↓` |
| New tab / next tab / previous tab | `⌘T` / `⇧⌘]` / `⇧⌘[` |
| Open a tab by number | `⌘1`–`⌘9` |
| Next waiting session | `⌘J` |
| Dismiss the open waiting session | `⌘D` |
| Open a waiting session by number | `⌥1`–`⌥9` |
| Move session to previous / next tab | `⌃⌘←` / `⌃⌘→` |
| Sidebar | `F1` Todos · `F2` Automations · `F3` Long-term · `⌘B` show or hide |
| Show a phone | `⌘I` |
| Add todo | `⌘N` |
| Translate selection | `⇧Tab` |
| Dictation | `` ` `` |
| Settings | `⌘,` |

## Build

Building needs an Apple silicon Mac with macOS 14 or later, Xcode with its Metal toolchain, and Homebrew's `tmux`, `python3` and `uv`.

```sh
xcodebuild -downloadComponent MetalToolchain   # once
scripts/build-engine.sh                        # builds the Ghostty 1.4.0 engine with patches/ into vendor/ (once)
scripts/build-tmux.sh                          # builds tmux 3.7b with patches/ into vendor/ (once)
scripts/setup-voice.sh                         # installs the local speech model (once)
scripts/build-app.sh                           # builds dist/Harbor.app
swift test                                     # runs the core tests
```

Delete `~/Applications/Harbor.app` and copy `dist/Harbor.app` there. Copying over it instead can end every session, because the tmux server runs from inside the app. macOS asks for microphone access the first time dictation is used.

## How it works

- Every session runs on a private tmux server at `~/Library/Application Support/Harbor/tmux.sock`, so quitting Harbor does not stop it.
- Harbor brings its own tmux 3.7b. The usual one gives up on an image that takes more than five seconds to arrive, and prints the rest of it as text; the patch in `patches/` waits as long as data keeps coming. A new tmux is used once the running server has ended, which ends its sessions too.
- The Ghostty engine is built with a patch and without its crash handler. The patch keeps Harbor from freezing when a terminal that is printing is closed, as a change of tabs does. The handler is passed on to every program in the sessions, and one that crashed there ended Harbor too. Harbor's own crashes are in `~/Library/Logs/DiagnosticReports`.
- State is saved in the same folder: `workspace.json` (tabs, positions, names, folders, conversations), `settings.json`, `accounts.json`, `automations.json` and `todos.json`. Plain shell output is not restored after a restart.
- After a restart, Claude Code conversations are found in each account's `sessions` folder (`~/.claude/sessions` for the default account) and Codex conversations in `~/.codex/state_5.sqlite`.
- Codex uses its one login in `~/.codex`.
- The waiting bar reads each agent's screen every 1.5 seconds, or every 3 seconds while Harbor is in the background. An open menu or a reply ending in a question needs an answer; other finished replies stay on the bar until they are dismissed with `⌘D`.
- Worktrees count as their main repository when sessions sort into tabs. Sessions moved by hand and renamed tabs are left where they are.
- Usage is read every 15 minutes from Claude Code's `/usage` and from Codex's app server.
- Todos: open Linear issues were moved over once, on 2026-12-20, and keep their issue keys. Harbor does not sync with Linear.

## Where to change things

| What | Where |
| --- | --- |
| Screens | `Sources/Harbor/UI` |
| Shortcuts and their defaults | `Sources/Harbor/Shortcuts/ShortcutAction.swift` |
| Translation instructions | `Sources/Harbor/Assistant/AssistantProcess.swift` |
| On-screen wording | `Sources/Harbor/App/Labels.swift` |
| Font and colors | your Ghostty config (`~/.config/ghostty/config`) |
| tmux behavior | `Resources/tmux.conf`, and `patches/` for its source |

## License

[MIT](LICENSE). Ghostty, tmux with its libraries, and the JetBrains Mono font, which Harbor includes, keep their own licenses.
