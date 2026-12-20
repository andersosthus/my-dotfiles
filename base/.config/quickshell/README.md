# Quickshell config — bar, launcher + notifications

Tokyo Night themed unified shell for Hyprland: per-monitor top bar
(power menu, workspaces, clock + calendar, cpu/mem/gpu, network, bluetooth,
volume, battery, tray, notifications), an IPC-toggled app launcher /
command palette, and a notification daemon with toasts and a history
panel. Replaces Wayle + dmenu + swaync.

## Running

Run it in the foreground while iterating, so you see the log:

```
qs
```

Every file hot-reloads on save.

## Hyprland integration

```
exec-once = qs
bind = SUPER, SPACE, exec, qs ipc call launcher toggle
bind = SUPER, COMMA, exec, qs ipc call notifications closeLatest
bind = SUPER SHIFT, COMMA, exec, qs ipc call notifications closeAll
bind = SUPER CTRL, COMMA, exec, qs ipc call notifications toggleCenter
bind = SUPER ALT, COMMA, exec, qs ipc call notifications toggleDnd
```

Quickshell is the notification daemon, so nothing else may own
`org.freedesktop.Notifications` (`systemctl --user disable --now swaync`).

Launcher keys: type to filter, Up/Down (or Tab/Shift+Tab, Ctrl+N/P, Ctrl+J/K)
to select, PageUp/PageDown to jump, Enter to launch, Esc to close.
Apps with desktop actions show a chevron: Shift+Enter, Right (at end of
input) or right-click opens them; Esc, Left or Backspace on empty goes back.
Typing the app name and part of an action name, in either order
(`brave inc` / `inc brave`), lists the matching action directly.
The toggle keybind also closes it.
Typing `:` switches to command mode (`:shutdown`, `:reboot`, `:lock`);
commands live in the `commands` list in Launcher.qml — append an entry to
add one.

## Layout

```
shell.qml                      entry point: bar per monitor + launcher
theme/Theme.qml                Tokyo Night palette + layout constants (singleton)
services/Audio.qml             Pipewire sink/source/app-stream wrapper (singleton)
services/Battery.qml           UPower display device wrapper (singleton)
services/SystemStats.qml       cpu/mem/gpu/vram usage, per-core usage + temps (singleton)
services/Notifications.qml     notification server, history, toasts, DND, IPC (singleton)
services/NetworkState.qml      NetworkManager wrapper: wired/wifi mode, wifi scan list (singleton)
services/BluetoothState.qml    BlueZ wrapper: adapter, sorted device list (singleton)
modules/bar/Bar.qml            PanelWindow: power/workspaces | clock | usage/net/bt/vol/bat/tray/notif
modules/bar/SystemMenu.qml     power icon (far left), opens SystemPopup
modules/bar/SystemPopup.qml    lock / log out / restart / shut down buttons
modules/bar/Workspaces.qml     Hyprland workspace pills, click to switch
modules/bar/Clock.qml          SystemClock text; click = calendar popup
modules/bar/CalendarPopup.qml  month calendar (Monday-first, ISO week numbers)
modules/bar/NetworkWidget.qml  ethernet, or wifi strength + SSID; click = network popup
modules/bar/NetworkPopup.qml   ethernet status + wifi list: connect, password, forget, toggle
modules/bar/BluetoothWidget.qml  connected device / count; hidden without an adapter
modules/bar/BluetoothPopup.qml   power switch, scan, pair / connect / forget devices
modules/bar/SysTray.qml        StatusNotifierItem tray with menus
modules/bar/Volume.qml         click = mixer popup, right-click = mute, scroll = volume
modules/bar/VolumePopup.qml    mixer: master output/input + per-app streams
modules/bar/VolumeRow.qml      mute button + slider for one PwNode
modules/bar/SystemUsage.qml    cpu/mem/gpu/vram labels; click cpu = per-core popup, hover gpu = card name
modules/bar/CpuPopup.qml       per-thread usage bars + per-core temperature
modules/bar/BarTooltip.qml     hover tooltip (title + dim subtitle), no focus grab
modules/bar/BatteryWidget.qml  hidden on machines without a battery
modules/bar/BarLabel.qml       fixed-width bar text (reserves room for "100%")
modules/bar/NotificationWidget.qml  bell + count; click = center, right = DND, middle = clear
modules/launcher/Launcher.qml  overlay-layer launcher + ":" command palette, IpcHandler
modules/notifications/NotificationPopups.qml  toast stack, top-right of focused monitor
modules/notifications/NotificationCenter.qml  history panel (Esc / outside click closes)
modules/notifications/NotificationCard.qml    one notification (shared by both)
```

Cross-directory imports use root-relative form (`import qs.theme`,
`import qs.services`). Files in the same directory see each other without
imports. Singletons use `pragma Singleton` with a `Singleton` root.

## LSP

Create an empty `.qmlls.ini` in this directory; Quickshell fills it in on
next launch (import paths, singleton + qs.* import support). Keep it and
`.qmllint.ini` out of git — both are machine-specific.

## Notes / known rough edges

- Icons throughout (bar, popups, launcher) are Nerd Font glyphs; the theme
  font must be a patched Nerd Font or they render as boxes.
- Tray menu positioning is basic (anchored below the icon); some SNI apps
  ship odd menus.
- The launcher ranks fuzzy matches (name, generic name, keywords, comment)
  boosted by frecency; usage lives in `Quickshell.statePath("launcher.json")`
  (~/.local/state/quickshell/by-shell/<id>/). Terminal=true apps open via
  the `terminal` property in Launcher.qml (ghostty). Command mode (`:`)
  gets a magenta border; commands are ranked by frecency too
  (stored as `:<name>` in the same file).
- Network needs NetworkManager; scanning only runs while the popup is open.
- Bluetooth only does "just works" pairing (no PIN/passkey agent); newly
  paired devices are trusted so they reconnect automatically. Discovery
  only runs while the popup is open.
- Notifications: toasts hide after their timeout (default 5s, paused on
  hover; critical ones stay) but remain in the center until dismissed.
  Click = default action, middle click / × = dismiss. DND hides toasts
  except critical ones and survives reloads. Inline replies and sounds
  aren't implemented.
- The launcher covers the focused monitor with a dimmed backdrop; clicking
  outside the card closes it.

## Next steps that fit this structure

- OSD popups (volume/brightness) reusing services/Audio.qml
- Media widget via Quickshell.Services.Mpris
- Per-monitor bar variations by branching on `modelData.name` in Bar.qml
