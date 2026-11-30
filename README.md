# mac-keyboard-notif

Flashes the MacBook keyboard backlight when a Claude Code session needs you.

Uses the private CoreBrightness `KeyboardBrightnessClient` API (Apple Silicon MacBooks). It may break on future macOS versions.

```sh
swiftc -O kbflash.swift -o kbflash
./kbflash 4 150   # 4 flashes, 150ms apart; restores original brightness
./kbflash --get   # print current brightness
```

Claude Code hook (`~/.claude/settings.json`):

```json
"hooks": {
  "Notification": [{ "hooks": [{ "type": "command", "command": "/path/to/kbflash 4 150", "timeout": 10 }] }]
}
```
