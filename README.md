# TileTok

A menu-bar-only macOS window tiler driven entirely by keyboard shortcuts. Hold **Control + Option + Command** (⌃⌥⌘) and press a key below. The original **Control + Option + Shift** (⌃⌥⇧) shortcuts also work.

| Shortcut | Action |
| --- | --- |
| ⌃⌥⌘ ← | Left ½ → ⅔ → ⅓ → left ½ of the next display → … |
| ⌃⌥⌘ → | Right ½ → ⅔ → ⅓ → next display → … |
| ⌃⌥⌘ ↑ | Top ½ → ⅔ → ⅓ → next display → … |
| ⌃⌥⌘ ↓ | Bottom ½ → ⅔ → ⅓ → next display → … |
| ⌃⌥⌘ [ | Top-left quarter; press again to move to the next display |
| ⌃⌥⌘ ] | Top-right quarter; again → next display |
| ⌃⌥⌘ ; | Bottom-left quarter; again → next display |
| ⌃⌥⌘ ' | Bottom-right quarter; again → next display |
| ⌃⌥⌘ F | Fill the display; again → fill the next display |

The shortcuts never reach the focused app, but apps that display keystrokes on
screen can still see them.

Sizes are relative to the display's usable area (excluding the menu bar and
Dock). With one display, the cycle wraps back to ½ on the same display.

## Build and run

```bash
make run       # build build/TileTok.app and launch it
make install   # copy to /Applications and launch
make test      # unit tests for the tiling logic
```

On first launch macOS asks for **Accessibility** access (System Settings ›
Privacy & Security › Accessibility). TileTok needs it to move other apps'
windows. It also asks for **Input Monitoring** (Privacy & Security › Input
Monitoring), which its keyboard hook needs to see the shortcuts you type;
without it the shortcuts do nothing. Once you grant it, TileTok picks it up
within a couple of seconds, with no relaunch. To keep these permissions across
rebuilds, sign with a stable identity:
create a git-ignored `signing.local.env` at the repo root with either

```bash
DEVELOPMENT_TEAM=YOUR_TEAM_ID       # uses that team's Apple Development certificate
CODESIGN_IDENTITY="Apple Development: ..."   # or a specific identity
```

Both can also be passed as environment variables. Without either, the build is
signed ad hoc and you'll need to re-grant both permissions after each rebuild.

The menu bar icon lists every shortcut, shows whether Accessibility access is
granted (and offers to grant Input Monitoring if it's missing), and has a Launch at Login toggle. Launch at Login turns itself on the
first time TileTok runs; switching it off in the menu sticks.

## Troubleshooting

If nothing moves, check the log:

```bash
log stream --level debug --predicate 'subsystem == "com.schukin.tiletok"'
```

"Accessibility returned the app element in place of its windows" means macOS
itself has stopped exposing windows to every Accessibility client, including
other window managers. On macOS 27 this happens after WindowServer
restarts without a full reboot; restarting the Mac fixes it.

To trigger tiling without the hotkeys (handy for testing):

```bash
defaults write com.schukin.tiletok EnableDebugCommands -bool YES   # then relaunch
swift scripts/tile.swift left com.apple.finder
```
