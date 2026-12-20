# Harbor

A small native macOS terminal for running many agent sessions. Swift and AppKit around Ghostty's engine, with tmux keeping every session alive.

- `scripts/build-engine.sh`: builds the Ghostty 1.4.0 engine into `vendor/` (once)
- `scripts/build-app.sh`: builds `dist/Harbor.app`
- `scripts/setup-voice.sh`: installs the local speech model for dictation (once)
- `swift test`: runs the core tests

## How it works

- A tab has five columns. A column can be cut into two halves, so a tab holds up to ten sessions. Closing one moves the later ones forward.
- When Claude Code or Codex starts, its session moves to the tab of its project. Worktrees count as their main repository. Sessions moved by hand and tabs with a custom name are left alone. A full tab gets a second one for the same project.
- Each session runs on a private tmux server (`~/Library/Application Support/Harbor/tmux.sock`). Quitting Harbor does not stop sessions.
- Tabs, places, names, folders and the running Claude Code or Codex conversation are saved in `workspace.json`. After the Mac restarts, a session opens its conversation again when its tab is first shown. Output of plain shells is not restored.
- The waiting bar reads each agent's screen: open menus and replies that end with a question need an answer, other finished replies leave the bar once opened. Items open in a panel above the current tab, where the session can be answered or closed.
- Dragging selects text in Ghostty. The translate shortcut then opens a Claude Code helper without tools. One spare helper stays ready for five minutes after use.
- Dictation: the dictation shortcut (Option+Space by default) works in every app. Speaking starts in the session that has the cursor, which turns green, and the text goes there even if the cursor moves. Qwen3-ASR 1.7B runs on this Mac through MLX in a helper process; nothing leaves the Mac. Escape cancels.
- Handy (until dictation replaces it): Harbor follows Handy's log to learn when a recording starts and remembers the session that had the cursor. Handy's paste and Return go to that session. This needs Handy's log level to stay at debug, and Harbor to be the front app when the text arrives.
- Fonts and terminal key bindings come from the Ghostty config. Colors come from `Resources/theme.conf`.

## Where to change things

- Screens: `Sources/Harbor/UI`
- Shortcuts and their defaults: `Sources/Harbor/Shortcuts/ShortcutAction.swift`
- Translation instructions: `Sources/Harbor/Assistant/AssistantProcess.swift`
- Wording: `Sources/Harbor/App/Labels.swift`
- tmux behaviour: `Resources/tmux.conf`
