# slskit

macOS window-layer toolkit that drives Dock's private SkyLight APIs directly: `SLSSetWindowSubLevel` / `SLSSetWindowLevel`, alpha, shadow, sticky tags, ordering, cross-Space moves.

Requires SIP debug restrictions to be disabled (`csrutil enable --without debug`).

```
slsctl  ──XPC (Mach service io.github.neonmz.slskit.gate.<uid>)──▶  sls_gate (launchd system daemon, root)
                                                   │  stdin FIFO / stdout log
                                                   ▼
                                                 lldb  ──attach──▶  Dock.app
                                                              └─ SkyLight SLS* calls
```

## Components

| File | Installed as | Notes |
|---|---|---|
| `src/slsctl.swift` | `/usr/local/bin/slsctl` | Client (Swift, arm64). Resolves `mouse` / `focused` windows through public AppKit/CoreGraphics, sends commands to the gate over XPC. |
| `src/sls_gate.swift` | `/usr/local/libexec/slskit/sls_gate` | Root daemon. Keeps a persistent LLDB attached to Dock, validates arguments, renders LLDB expressions from whitelisted templates, reattaches after Dock restarts. |
| `src/sls_commands.json` | `/usr/local/libexec/slskit/commands.json` | Command registry (root:wheel, 0600). Each entry is an argument schema plus fixed LLDB expression templates. |
| `src/sls_daemon.swift` | `/usr/local/bin/sls_daemon` | Lifecycle wrapper around launchd: `start` / `stop` / `status`. |
| `src/io.github.neonmz.slskit.gate.plist.in` | `/Library/LaunchDaemons/io.github.neonmz.slskit.gate.<uid>.plist` | LaunchDaemon template (rendered and installed by `make install`). |
| `examples/skhdrc.snippet` | `~/.skhdrc` | Example hotkey bindings. |

Runtime state:

- Installed binaries `/usr/local/bin/{slsctl,sls_daemon}` (root:wheel 755)
- Root daemon + registry `/usr/local/libexec/slskit/{sls_gate,commands.json}` (root:wheel; registry 0600)
- launchd job `io.github.neonmz.slskit.gate.<uid>` in the `system` domain, plist at `/Library/LaunchDaemons/io.github.neonmz.slskit.gate.<uid>.plist`
- User runtime state `~/.local/sls/` (0700): `ready`, `gate.pid`, `gate.log`, `lldb.log`
- Root runtime state `/var/root/.sls/<uid>/` (0700): `in` FIFO, `out`, `lldb.pid`

## Install

Needs Xcode Command Line Tools (`swiftc`).

```sh
make check        # type-check, compile, plist lint, registry self-test
make build        # build everything into build/
make install      # sudo-install binaries, daemon, registry and LaunchDaemon plist
```

`make install` installs root-owned copies into `/usr/local/bin`, `/usr/local/libexec/slskit` and `/Library/LaunchDaemons`; the LaunchDaemon is rendered for the invoking user (the real uid under `sudo`).

Start or restart the service after installing or updating (asks for admin password):

```sh
sls_daemon stop
sls_daemon start
slsctl ping        # expect OK 1
```

`sls_daemon start` loads the installed job with `launchctl bootstrap system` and waits for the gate to report ready. LLDB attaches to Dock lazily on the first command, so the service can start before the GUI session exists.

## Usage

```sh
slsctl --list                     # list all commands
slsctl sublayer_toggle mouse      # toggle window under cursor: above <-> normal
slsctl sublayer focused above     # target window (wid / mouse / focused)
slsctl get_sublevel 18303
slsctl get_alpha focused
slsctl layer 18303 floating       # classic layer (optional, not bound by default)
```

Hotkeys are in `examples/skhdrc.snippet`.

### Commands

- **Layer**: `sublayer`, `sublayer_raw`, `layer`, `layer_raw`, `sublayer_toggle` (client-side)
- **Read**: `get_sublevel`, `get_level`, `get_alpha`, `get_bounds`
- **Appearance**: `window_opacity`, `window_opacity_fade` (client-side), `window_opaque`, `window_resolution`, `window_blur`, `window_shadow_on/off` (alias `window_shadow`)
- **Tags**: `window_sticky_on/off` (alias `window_sticky`)
- **Ordering**: `window_order`, `window_order_in`, `window_raise`, `swap_proxy_in/out`
- **Move / Spaces**: `window_move`, `window_to_space`, `windows_to_space`
- **Debug**: `ping`, `stmt_probe`

## Security model

- The gate is a launchd system daemon exposing the XPC Mach service `io.github.neonmz.slskit.gate.<uid>`. launchd guarantees a single instance per user and restarts it if it crashes (`KeepAlive` on unsuccessful exit).
- Root only executes root-owned files under `/usr/local/libexec/slskit/` and `/Library/LaunchDaemons/`; nothing root-side lives in a user-writable directory.
- The gate only serves peers whose effective uid matches the user configured in the plist (`SLS_USER`); connections from other uids are cancelled.
- Clients cannot run arbitrary LLDB commands. They pick a whitelisted command from `commands.json` and pass typed arguments; every expression comes from a root-owned template.
- Arguments are validated by type (`uint32`, `int`, `float`, `bool`, `uint64`, `enum`, arrays, ...).
- The registry is checked against a hardcoded `FORBIDDEN_SYMBOLS` blacklist (`SLSShowSpaces`, `SLSHideSpaces`, `SLSManagedDisplaySetCurrentSpace`, `SLSSetDefaultSpace`, `SLSSpaceCreate/Destroy`, `SLSMoveManagedSpaceToDisplayIndex` and the matching transaction calls). Startup is refused if any template contains one.
- `cleanup()` removes public files only when `gate.pid` matches its own pid, so it cannot delete another instance's files.

## Multi-user and Dock lifecycle

- Every user gets an isolated daemon instance: label / Mach service `io.github.neonmz.slskit.gate.<uid>`, plist `io.github.neonmz.slskit.gate.<uid>.plist`, private state `/var/root/.sls/<uid>/`. With fast user switching each instance only serves its own uid and only attaches to the Dock owned by that uid (`pgrep -u <uid> -x Dock`), so background sessions don't interfere.
- LLDB is spawned lazily on the first request. If the user's Dock isn't running yet (boot, logout), the gate stays up and returns `Dock not running` instead of dying.
- If Dock restarts, the next request detects the new pid and reattaches the existing LLDB. If LLDB itself exited, a fresh LLDB is spawned and the expression index / mirror offset are reset.
- One uid with several simultaneous GUI sessions (multiple Docks for the same user) is not distinguished; the first matching Dock is used.

## Caveats

- **Never call `SLSFindWindowAndOwner` inside Dock**: it raises `EXC_GUARD` and Dock gets SIGKILLed. Window hit-testing is done client-side with public CoreGraphics.
- Do not call the blacklisted Space visibility/switching APIs. Windows can be moved to an existing space (`window_to_space`); creating, destroying, or switching spaces is not implemented.
- `window_move` moves the whole window group and reassociates spaces; `window_opacity` / `window_opacity_fade` only change alpha, not window level.
- Classic `layer` overrides apps that set their own window level; use it sparingly.
- When Dock restarts, the gate detaches and reattaches to the new pid automatically. `start` also cleans up leftover LLDB and gate processes.
- `slsctl` targets macOS 26 arm64 Dock and LLDB; re-verify symbol behavior after OS upgrades.

## Layout

```
slskit/
├── Makefile
├── README.md
├── examples/
│   └── skhdrc.snippet
└── src/
    ├── slsctl.swift
    ├── sls_gate.swift
    ├── sls_daemon.swift
    ├── sls_commands.json
    └── io.github.neonmz.slskit.gate.plist.in
```
