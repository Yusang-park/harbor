# Harbor

A small native macOS terminal for running many agent sessions. Swift and AppKit around Ghostty's engine, with tmux keeping every session alive.

- `scripts/build-engine.sh`: builds the Ghostty 1.4.0 engine into `vendor/` (once)
- `scripts/build-app.sh`: builds `dist/Harbor.app`
- `scripts/setup-voice.sh`: installs the local speech model for dictation (once)
- `swift test`: runs the core tests

## How it works

- The top row switches between four screens: sessions (Control+1), automations (Control+2), long-term sessions (Control+3) and todos (Control+4). Claude and Codex plan usage sits on the right; it is read every 15 minutes from Claude Code's `/usage` and Codex's app server.
- A tab has five columns. A column can be cut into two halves, so a tab holds up to ten sessions. Closing one moves the later ones forward, and a cut column that loses a session becomes whole again.
- Control+Space opens the new session window: a first message, pasted images (Control+V), a folder and Claude Code, Codex or a plain terminal. Images are saved under `attachments/` and passed to the agent by path.
- Clicking a word that names an existing file (absolute, `~/` or relative to the session's folder, `:line` allowed) shows it with Quick Look beside the sessions. Clicking it again closes it.
- When Claude Code or Codex starts, its session moves to the tab of its project. Worktrees count as their main repository. Sessions moved by hand and tabs with a custom name are left alone. A full tab gets a second one for the same project.
- Each session runs on a private tmux server (`~/Library/Application Support/Harbor/tmux.sock`). Quitting Harbor does not stop sessions.
- Tabs, places, names, folders and the running Claude Code or Codex conversation are saved in `workspace.json`. After the Mac restarts, a session opens its conversation again when its tab is first shown. Output of plain shells is not restored.
- The waiting bar reads each agent's screen: open menus and replies that end with a question need an answer, other finished replies leave the bar once opened. Items open in a panel above the current tab, where the session can be answered or closed.
- Command+L moves a session to the long-term screen and back. Long-term sessions keep running and still reach the waiting bar; Enter opens one in the panel.
- Automations run `claude -p` in their folder on a schedule (time of day, chosen weekdays), in the background, and only report. A run missed while the Mac slept happens once when it wakes. The first line of the report is its result. New reports reach the waiting bar; Enter continues the run's conversation in a new session. Stored in `automations.json`.
- Todos are Harbor's own, stored in `todos.json`, one column per project plus a column of everything with a date. Command+N adds one (text, dictation, images, project, day). Open Linear issues were moved here once on 2026-12-20; each keeps its issue key as a link.
- Dragging selects text in Ghostty. The translate shortcut then opens a Claude Code helper without tools. One spare helper stays ready for five minutes after use.
- Dictation: the dictation shortcut (Option+Space by default) works in every app. Speaking starts in the session that has the cursor, which turns green, and the text goes there even if the cursor moves. Qwen3-ASR 1.7B runs on this Mac through MLX in a helper process; nothing leaves the Mac. Escape cancels. The model (about 2.5 GB) loads when speaking starts and leaves memory after 20 minutes without use, unless the setting keeps it loaded. In an open window, dictation types into its text field.
- Handy (until dictation replaces it): Harbor follows Handy's log to learn when a recording starts and remembers the session that had the cursor. Handy's paste and Return go to that session. This needs Handy's log level to stay at debug, and Harbor to be the front app when the text arrives.
- Fonts and terminal key bindings come from the Ghostty config. Colors come from `Resources/theme.conf`.

## Where to change things

- Screens: `Sources/Harbor/UI`
- Shortcuts and their defaults: `Sources/Harbor/Shortcuts/ShortcutAction.swift`
- Translation instructions: `Sources/Harbor/Assistant/AssistantProcess.swift`
- Wording: `Sources/Harbor/App/Labels.swift`
- tmux behaviour: `Resources/tmux.conf`
