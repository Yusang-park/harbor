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
2. Install tmux: `brew install tmux`.
3. The app is not notarized, so open it the first time by right-clicking `Harbor.app` and choosing Open, or run `xattr -dr com.apple.quarantine /Applications/Harbor.app`.
4. For dictation, run `scripts/setup-voice.sh` from this repository once.

## Contents

- [Install](#install)
- [Sessions](#sessions)
- [Waiting sessions](#waiting-sessions)
- [New session window](#new-session-window)
- [File preview](#file-preview)
- [Automations](#automations)
- [Long-term sessions](#long-term-sessions)
- [Todos](#todos)
- [Dictation and translation](#dictation-and-translation)
- [Settings and shortcuts](#settings-and-shortcuts)
- [Build](#build)
- [How it works](#how-it-works)

## Sessions

The top row switches between four screens: Sessions `⌘F1`, Automations `⌘F2`, Long-term `⌘F3` and Todos `⌘F4`. Claude and Codex usage is shown on the right.

- **Columns that share the width.** One session fills the tab, and each new one adds a column, up to five, all of equal width. `⇧⌘D` cuts a column in two, so a tab holds up to ten sessions. When a session closes, the rest widen to fill the space.
- **A tab for each project.** When Claude Code or Codex starts in a session, the session moves to its project's tab, and a full tab gets a second one for the same project. The number of sessions per tab is set in Settings.
- **Arranged by hand, as in Ghostty.** A handle appears at the top of a session when the pointer is near. Dragged onto another session, the place it will go turns blue: over the left or right half it goes in a column before or after that session, and over the top or bottom of that session's terminal it shares its column. Dropped on a tab it moves there, and dropped on "+ New tab" it gets a tab of its own. Tabs are reordered the same way, and a double-click on a session title or a tab renames it. The session with the cursor has a blue border.
- **Restored after a restart.** Tabs, positions and running Claude Code or Codex conversations come back. Each conversation reopens when its tab is first shown.
- **Several Claude accounts.** Settings list every Claude login on the Mac, and the chosen account runs new sessions, translation, automations and the usage meter through its own `CLAUDE_CONFIG_DIR`. Open sessions keep the account they started with. "Add account" opens a new session to sign in, and accounts from Orca are imported on first launch.
- **Ghostty's look.** Font, size, theme colors and terminal keys all come from your Ghostty config, so sessions look as they do in Ghostty.

## Waiting sessions

![A finished session opened as a panel above the tab](docs/images/en/waiting.png)

Sessions that have finished or need an answer wait in a bar at the bottom, marked by color: red needs an answer, green has finished and blue is an automation report. `⌘J` opens the next one and `⌥1`–`⌥9` open one by number. A waiting session opens in a panel above the current tab, where it can be answered, dismissed with `⌘D`, closed with `⌘W` or followed to its tab with `⌘Enter`.

`⌘⇧` and an arrow move between sessions, as in Ghostty. Past the top session they reach the tab row, past the bottom one the waiting bar, where Enter opens the item under the cursor.

## New session window

![The new session window with a message, a pasted image, a folder and an agent](docs/images/en/new-session.png)

`⌃Space` opens it anywhere in Harbor, and so does clicking an empty slot. The window takes the first message and images pasted with `⌃V`, and `Tab` moves on to the folder and the agent: Claude Code, Codex or a plain terminal.

## File preview

![An image path clicked in a session, shown beside the sessions](docs/images/en/preview.png)

Clicking a file path in a session shows the file on the right in Quick Look. Paths can be absolute, start with `~/` or be relative to the session's folder, and may end in `:line`. Clicking the path again, or ×, closes it.

## Automations

![The automations screen, grouped by purpose, with the latest report on the right](docs/images/en/automations.png)

An automation runs `claude -p` in its folder at a set time on chosen weekdays. It runs in the background and only reads and reports: it never changes files, publishes or sends anything. The first line of a report is its result, and new reports appear among the waiting sessions.

`Enter` continues a run's conversation in a new session, `R` runs an automation now and `N` adds one. A run missed while the Mac was asleep happens once when it wakes.

## Long-term sessions

![The Long-term screen listing a session that keeps running](docs/images/en/long-term.png)

For work that runs for days, `⌘L` moves a session from its tab to the Long-term screen. It keeps running and still appears among the waiting sessions. `Enter` opens it in a panel, and `⌘L` moves it back to a tab.

## Todos

![The todo board with a column per project and a column of dated todos](docs/images/en/todos.png)

Harbor keeps its own todo list on the Mac. Each project has a column, and the Scheduled column on the right lists dated todos in order, along with automations due within a week. `Space` completes a todo, `P` marks it in progress, `Enter` edits it and `S` starts a session from it.

![Adding a todo with ⌘N: text, project and a day](docs/images/en/quick-todo.png)

`⌘N` adds a todo from anywhere, with text, dictation or pasted images, a project and an optional day such as `12/24`, `2027-02-03`, `오늘` (today) or `내일` (tomorrow).

## Dictation and translation

- **Dictation, `⌥Space` in any app.** The session that has the cursor when speaking starts turns green and receives the text, even if the cursor moves on. [Qwen3-ASR 1.7B](https://huggingface.co/mlx-community/Qwen3-ASR-1.7B-8bit) runs on the Mac through MLX, so no audio leaves it. The model (about 2.5 GB) loads when speaking starts and is unloaded after 20 minutes without use, unless Settings keep it loaded. While a Harbor window is open, the text goes into its text field.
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
| Screens | `⌘F1` Sessions · `⌘F2` Automations · `⌘F3` Long-term · `⌘F4` Todos |
| Add todo | `⌘N` |
| Translate selection | `⇧Tab` |
| Dictation | `⌥Space` |
| Settings | `⌘,` |

## Build

Building needs an Apple silicon Mac with macOS 14 or later, Xcode with its Metal toolchain, and Homebrew's `tmux`, `python3` and `uv`.

```sh
xcodebuild -downloadComponent MetalToolchain   # once
scripts/build-engine.sh                        # builds the Ghostty 1.4.0 engine into vendor/ (once)
scripts/setup-voice.sh                         # installs the local speech model (once)
scripts/build-app.sh                           # builds dist/Harbor.app
swift test                                     # runs the core tests
```

Copy `dist/Harbor.app` to `~/Applications`. macOS asks for microphone access the first time dictation is used.

## How it works

- Every session runs on a private tmux server at `~/Library/Application Support/Harbor/tmux.sock`, so quitting Harbor does not stop it.
- State is saved in the same folder: `workspace.json` (tabs, positions, names, folders, conversations), `settings.json`, `accounts.json`, `automations.json` and `todos.json`. Plain shell output is not restored after a restart.
- After a restart, Claude Code conversations are found in each account's `sessions` folder (`~/.claude/sessions` for the default account) and Codex conversations in `~/.codex/state_5.sqlite`.
- Codex uses its one login in `~/.codex`.
- The waiting bar reads each agent's screen every 1.5 seconds, or every 3 seconds while Harbor is in the background. An open menu or a reply ending in a question needs an answer; other finished replies stay on the bar until they are dismissed with `⌘D`.
- Worktrees count as their main repository when sessions sort into tabs. Sessions moved by hand and renamed tabs are left where they are.
- Usage is read every 15 minutes from Claude Code's `/usage` and from Codex's app server.
- Todos: open Linear issues were moved over once, on 2026-12-20, and keep their issue keys. Harbor does not sync with Linear.
- Handy, until built-in dictation replaces it: Harbor watches Handy's log for the start of a recording and sends the text to the session that had the cursor at that moment. Handy's log level must be set to debug.

## Where to change things

| What | Where |
| --- | --- |
| Screens | `Sources/Harbor/UI` |
| Shortcuts and their defaults | `Sources/Harbor/Shortcuts/ShortcutAction.swift` |
| Translation instructions | `Sources/Harbor/Assistant/AssistantProcess.swift` |
| On-screen wording | `Sources/Harbor/App/Labels.swift` |
| Font and colors | your Ghostty config (`~/.config/ghostty/config`) |
| tmux behavior | `Resources/tmux.conf` |
