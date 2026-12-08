# Horizon

A break reminder for the Mac menu bar. Every 20 minutes it covers the screen for 20 seconds so
you look at something far away (the 20-20-20 rule), and it holds back when the moment is bad.

Horizon is an independent project, written from scratch. It is not affiliated with any other
break reminder.

## What it does

- **Breaks.** After a set work time the break covers every display with a countdown. The menu
  bar shows the minutes to the next one; the menu starts a break now, skips the next one, or
  pauses Horizon for a while.
- **Motto.** A line of your own under the countdown, set in Settings; leave it empty for none.
- **Skipping.** Casual (at any time), Balanced (after 5 seconds, the default) or Hardcore (never).
- **Away detection.** Time away from keyboard and mouse is no screen time. Three minutes away,
  a pause, or the Mac sleeping counts as a rest and starts the work time over.
- **Smart Pause.** Breaks wait during calls (microphone or camera in use), video playback,
  full-screen games, screen recording, and in apps you list. A cooldown follows, so the break
  does not hit the second a call ends. While you type or drag, a due break waits up to 30 seconds.
- **Start at login**, on by default; the switch is in Settings.

## Install

Needs macOS 14 or later and Xcode or the Swift toolchain.

```bash
make run
```

This builds `dist/Horizon.app`, copies it to `/Applications/Vibecode` (change `INSTALL` in the
Makefile for another folder) and starts it. The sun in the menu bar is Horizon. `make zip` packs
the app to hand on; such a copy is not notarized, so the first start needs
System Settings → Privacy & Security → Open Anyway.

## Privacy

Horizon asks for no macOS permission and makes no network connection. It reads no keys and
captures no screen; it only asks the system how long ago the last input was, whether a
microphone or camera is running, whether a player keeps the display awake, and which app is in
front. Settings stay in the app's preferences on your Mac.

## Limits

- "Call" means the default microphone or any camera is in use, so dictation holds breaks back
  too.
- "Video" means a player holds the display awake under a name that says so ("Video Wake Lock",
  "WebKit Media Playback", and the like). Keep-awake tools such as Amphetamine do not count; a
  player with an unusual name for its wake lock is missed.
- Screen recording is detected through a private macOS call; on a macOS without it, only that
  detector is off.

## Development

```bash
make test
```

`Sources/HorizonCore` holds the break logic with no clock and no screen of its own, which is
what the tests drive second by second. `Sources/Horizon` is the app around it. To see the
screens without opening a window, `HORIZON_SNAPSHOTS=/some/folder make test` saves them as PNGs.
`make icon` redraws the icon from `scripts/icon.swift`.

## License

Apache 2.0, see [LICENSE](LICENSE).
