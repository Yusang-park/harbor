<div align="center">

<img src="docs/images/icon.png" width="128" alt="Harbor icon: a paper boat">

# Harbor

**A lightweight, native take on Orca: one macOS terminal for many Claude Code and Codex sessions at once.**

English · [한국어](README.ko.md)

**[⬇ Download Harbor for Mac](https://github.com/Yusang-park/harbor/releases/latest/download/Harbor.zip)**

Apple silicon · macOS 14 or later

</div>

![Harbor running five agent sessions in one tab, with the waiting bar at the bottom](docs/images/en/sessions.png)

Harbor does what Orca does with a fraction of the weight: no Electron and no web view, only Swift and AppKit around [Ghostty](https://ghostty.org)'s terminal engine. It idles at about 130 MB and 1% CPU. Every session lives on a private tmux server, so nothing stops when Harbor quits or the Mac restarts. It is built for one person who keeps a dozen agents busy: sessions sort themselves into project tabs, finished replies line up at the bottom, and dictation runs on the Mac with no API.

## Install

1. [Download `Harbor.zip`](https://github.com/Yusang-park/harbor/releases/latest/download/Harbor.zip), unzip it and move `Harbor.app` to Applications.
2. Install tmux once: `brew install tmux`.
3. The app is not notarized, so macOS blocks the first open. Right-click `Harbor.app` and choose Open, or run `xattr -dr com.apple.quarantine /Applications/Harbor.app`.
4. For dictation, run `scripts/setup-voice.sh` once from this repository.

## Contents

- [Install](#install)
- [Sessions](#sessions)
- [Waiting bar](#waiting-bar)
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

The top row switches between four screens: sessions `⌃1`, automations `⌃2`, long-term `⌃3` and todos `⌃4`. Claude and Codex weekly usage sits on the right.

- **Five columns a tab.** `⇧⌘D` cuts a column into two halves, so a tab holds up to ten sessions. Closing one moves the later ones forward, and a cut column that loses a session becomes whole again.
- **Project tabs by themselves.** When Claude Code or Codex starts, its session moves to the tab of its project. A full tab gets a second one for the same project. The most sessions a tab collects is a setting.
- **Saved like before.** Tabs, places and the running Claude Code or Codex conversation come back after a restart. A session opens its conversation again when its tab is first shown.
- **Several Claude accounts.** Settings list every Claude login; the chosen one runs new sessions, translation, automations and the usage meter, through its own `CLAUDE_CONFIG_DIR`. Open sessions keep the account they started with. "Add account" signs in from a new session. Accounts that Orca kept are taken over on first launch.
- **Looks like Ghostty.** Fonts and terminal keys come from your Ghostty config. Colors match claude.ai's dark theme.

## Waiting bar

![A finished session opened from the waiting bar, as a panel above the tab](docs/images/en/waiting.png)

Sessions that finished, or need an answer, line up at the bottom. A yellow dot means the agent asked something. `⌘J` opens the next one and `⌥1`–`⌥9` open one by number. It opens in a panel above the current tab: answer it there, close it with `⌘W`, or go to its tab with `⌘Enter`.

## New session window

![The new session window with a message, a pasted image, a folder and an agent](docs/images/en/new-session.png)

`⌃Space` opens it from anywhere in Harbor. Write the first message, paste images with `⌃V`, then `Tab` to the folder and the agent: Claude Code, Codex or a plain terminal. Clicking an empty slot opens it too.

## File preview

![An image path clicked in a session, shown beside the sessions](docs/images/en/preview.png)

Click a file path in any session (absolute, `~/`, or relative to the session's folder, `:line` allowed) and Quick Look shows it on the right. Click it again or press × to close it.

## Automations

![The automations screen, grouped by what each one is for, with the latest report on the right](docs/images/en/automations.png)

An automation runs `claude -p` in its folder on a schedule: a time of day and chosen weekdays. It runs in the background and only looks and reports; it never changes files, publishes or sends anything. The first line of the report is the result, and new reports reach the waiting bar. `Enter` continues the run's conversation in a new session, `R` runs it now, and `N` adds one. A run missed while the Mac slept happens once when it wakes.

## Long-term sessions

![The long-term screen listing a session that keeps running](docs/images/en/long-term.png)

`⌘L` moves a session off its tab onto the long-term screen, for work that runs for days. It keeps running and still reaches the waiting bar. `Enter` opens it in the panel, and `⌘L` sends it back.

## Todos

![The todo board with one column per project and a column of everything with a date](docs/images/en/todos.png)

Harbor keeps its own todo list on the Mac. There is one column per project, and the column on the right lists everything with a date in order, together with automations due within a week. `Space` completes, `P` marks in progress, `Enter` edits, and `S` starts a session from the todo.

![Adding a todo with ⌘N: text, project and a day](docs/images/en/quick-todo.png)

`⌘N` adds one from anywhere: text, dictation, pasted images, a project and a day such as `12/24`, `2027-02-03`, `오늘` (today) or `내일` (tomorrow). A day is optional.

## Dictation and translation

- **Dictation, `⌥Space` in every app.** Speaking starts in the session that has the cursor, which turns green, and the text goes there even if the cursor moves on. [Qwen3-ASR 1.7B](https://huggingface.co/mlx-community/Qwen3-ASR-1.7B-8bit) runs on the Mac through MLX: nothing leaves the Mac. The model (about 2.5 GB) loads when speaking starts and leaves memory after 20 minutes without use, unless a setting keeps it loaded. In an open window, it types into the text field.
- **Translate or rewrite, `⇧Tab`.** Select text by dragging, then `⇧Tab` sends it to Claude Code (Sonnet by default) to translate or rewrite. It never uses macOS's built-in translation.

## Settings and shortcuts

![The settings screen with the model, dictation, session and tab shortcuts](docs/images/en/settings.png)

`⌘,` opens settings: every shortcut can be changed, along with the screen language (English or 한국어), the translation model, dictation and the most sessions a tab collects. The language follows the Mac's at first.

| Action | Default |
| --- | --- |
| New session | `⌃Space` |
| Close session | `⌘W` |
| Cut column in two | `⇧⌘D` |
| Move to long-term and back | `⌘L` |
| Move between slots | `⇧⌘←` `⇧⌘→` `⇧⌘↑` `⇧⌘↓` |
| New tab / next / previous | `⌘T` / `⇧⌘]` / `⇧⌘[` |
| Open a tab by number | `⌘1`–`⌘9` |
| Next waiting session | `⌘J` |
| Open a waiting session by number | `⌥1`–`⌥9` |
| Screens | `⌃1` sessions · `⌃2` automations · `⌃3` long-term · `⌃4` todos |
| Add a todo | `⌘N` |
| Translate selection | `⇧Tab` |
| Dictation | `⌥Space` |
| Settings | `⌘,` |

## Build

Needs an Apple silicon Mac with macOS 14 or later, Xcode with its Metal toolchain, and Homebrew's `tmux`, `python3` and `uv`.

```sh
xcodebuild -downloadComponent MetalToolchain   # once
scripts/build-engine.sh                        # builds the Ghostty 1.4.0 engine into vendor/ (once)
scripts/setup-voice.sh                         # installs the local speech model (once)
scripts/build-app.sh                           # builds dist/Harbor.app
swift test                                     # runs the core tests
```

Copy `dist/Harbor.app` to `~/Applications`. On first use macOS asks for the microphone, for dictation.

## How it works

- Each session runs on a private tmux server at `~/Library/Application Support/Harbor/tmux.sock`. Quitting Harbor does not stop sessions.
- Saved state lives in the same folder: `workspace.json` (tabs, places, names, folders, conversations), `settings.json`, `automations.json` and `todos.json`. Output of plain shells is not restored after a restart.
- After a restart, Claude Code conversations are found in `~/.claude/sessions` and Codex ones in `~/.codex/state_5.sqlite`.
- The waiting bar reads each agent's screen every 1.5 seconds (half as often while Harbor is in the background). Open menus and replies that end with a question need an answer; other finished replies leave the bar once opened.
- Worktrees count as their main repository when sessions sort into tabs. Sessions moved by hand and tabs with a custom name are left alone.
- Usage is read every 15 minutes from Claude Code's `/usage` and Codex's app server.
- Todos: open Linear issues were moved here once on 2026-12-20, and each keeps its issue key. Harbor does not sync with Linear.
- Handy (until built-in dictation replaces it): Harbor follows Handy's log to learn when a recording starts and sends the text to the session that had the cursor. This needs Handy's log level at debug.

## Where to change things

| What | Where |
| --- | --- |
| Screens | `Sources/Harbor/UI` |
| Shortcuts and their defaults | `Sources/Harbor/Shortcuts/ShortcutAction.swift` |
| Translation instructions | `Sources/Harbor/Assistant/AssistantProcess.swift` |
| Wording | `Sources/Harbor/App/Labels.swift` |
| Colors | `Resources/theme.conf` |
| tmux behaviour | `Resources/tmux.conf` |
