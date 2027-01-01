# hush

A small notifications suite for a Wayland session running [mako](
https://github.com/emersion/mako): a trinary filter, per-display placement, and
an SNI tray icon for the filter state.

- **`dnd-comms-toggle`** cycles a trinary filter over mako: **all** flow, only
  **work** flows, or **none**. `work` and `none` hide everything except an
  allowlist (battery, agent alerts, anything critical: not personal comms),
  and `work` also shows the work set. That set is either a hand-kept list of
  app names, or, where work apps arrive through a relay that names their
  origin, whatever a configured command prints, so work is decided by where a
  notification came from. Configured in `~/.config/hush/config`; see hush(1).
- **`mako-placement`** writes mako's `placement.active` include for the current
  display. It reads a per-shape config and the display density when a shape
  resolver is present, and falls back to a shipped single-output default
  otherwise (both are optional soft dependencies).
- **`comms-indicator`** is an SNI tray icon (an owned glyph, frame colour =
  state); left-click cycles the filter. It runs as a `--user` service.

## Install

```sh
git clone https://github.com/jello-d/hush ~/.hush
~/.hush/setup.sh install     # the shell tools + man + the mako config
~/.hush/setup.sh service     # + the tray icon (a venv-backed --user daemon)
# or: ~/.hush/setup.sh all
```

`install` is the shell mechanism + config (what a provisioning layer delegates
to); `service` is kept separate because the tray icon is a Python/D-Bus daemon
(it builds its own venv, so no external runner is needed). `setup.sh check`
audits the install; `setup.sh uninstall` reverses it.

The install is a COPY: everything lands in one tree, `~/.local/share/hush`
(the tray's venv included), and the commands on PATH, the man page and
`~/.config/mako/config` are symlinks into that tree. Nothing links back to the
checkout, so it can be moved or deleted after installing. Re-run `install`
to pick up changes. `setup.sh paths` lists every location hush uses.

## Dependencies

The system deps are `share/deps`, the only list (`setup.sh deps` prints it,
`check` probes it, a provisioner installs from it; grammar: shared-notes
`_install-placement.md`, "setup.sh deps"). `./setup.sh deps install`
installs the missing ones (`test` or `optional` for those scopes): it says
what is needed and that it takes root, then runs `sudo apt-get install`,
and `install` does the same on a terminal before placing anything. Beyond
it, the icon needs a StatusNotifierItem tray host (waybar's tray, or any
desktop's). Without a display-shape resolver (e.g. hwdp) hush uses its
single-output default. The tray icon's Python deps (`dbus-next`, `Pillow`)
are pulled into the venv by `setup.sh service`.

POSIX shell throughout, except the tray daemon (Python); no daemon in the core.
Apache-2.0.

## Development

An 80-column limit is enforced by a tracked pre-commit hook. Enable it once
per clone:

    git config core.hooksPath .githooks
