# personal-linux

Post-install setup for my Fedora Workstation (GNOME) machines.

## Install

On a fresh Fedora, from your regular user account (not with `sudo`):

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/Gabriel-Moya/personal-linux/refs/heads/master/boot.sh)"
```

`boot.sh` downloads this repository to a temporary directory and runs `sudo bash install.sh`.

## Modules

`install.sh` runs these modules in order. Modules in `modules/` run as root; the scripts in `modules/user/` run as the desktop user. `lib/` has the functions they share.

| Module | What it does |
|---|---|
| `repos` | RPM Fusion, Flathub, VS Code, Docker, Google Chrome and Brave repositories |
| `packages` | Flatpak apps (`packages/flatpak.txt`) and DNF packages (`packages/dnf.txt`) |
| `jetbrains-toolbox` | Installs JetBrains Toolbox in the user's home |
| `docker` | Enables Docker and adds the user to the `docker` group |
| `gnome` | Enables the AppIndicator and Dash to Dock extensions, dock settings and pinned apps (keeps the ones you already pinned and adds the ones missing from its list at the end) |
| `flameshot` | Opens Flameshot with the `Print` key and starts it at login (see [Flameshot](#flameshot)) |
| `discord-badge` | Shows Discord's unread counter on its dock icon (see [Discord badge](#discord-badge)) |
| `dotfiles` | Clones my [dotfiles](https://github.com/Gabriel-Moya/dotfiles) and links them in the user's home (see [Dotfiles](#dotfiles)) |
| `cedilla` | Makes `'` + `c` type `ç` on the US international layout (see [Cedilla](#cedilla)) |

To run only some modules, pass their names:

```bash
sudo bash install.sh gnome
```

Without a local copy of the repository, put `_` before the names. `bash -c` takes the first word after the script as the script's own name, so `boot.sh` stops with an error if a module name is there.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/Gabriel-Moya/personal-linux/refs/heads/master/boot.sh)" _ gnome
```

When a module fails, the modules that need it are skipped and the others still run. `packages` needs `repos`; `jetbrains-toolbox`, `docker`, `gnome`, `flameshot`, `discord-badge` and `dotfiles` need `packages`. The summary at the end shows the command that runs the failed and skipped modules again.

A module that runs alone stops with the name of the module to run first when what it needs is not installed.

## Flameshot

The `flameshot` module makes the `Print` key open Flameshot, and only that key:

- it removes `Print` from the shortcuts of GNOME's own screenshot tool;
- it adds a custom shortcut that runs `sh -c -- "QT_QPA_PLATFORM=wayland flameshot gui"`, the command that [Flameshot recommends](https://flameshot.org/docs/guide/wayland-help/) for GNOME on Wayland.

It also runs `flameshot config --autostart true`, so Flameshot starts in the background at the next login, with its icon in the system tray.

The screenshot button in the system menu, `Shift+Print` (whole screen) and `Alt+Print` (window) still use GNOME's tool. Your other custom shortcuts are kept, but if one of them already uses `Print`, remove it: only one can use the key.

To undo it, delete the Flameshot shortcut in Settings > Keyboard > View and Customize Shortcuts > Custom Shortcuts. Then give the key back to GNOME and turn off the start at login:

```bash
gsettings reset org.gnome.shell.keybindings show-screenshot-ui
flameshot config --autostart false
```

## Discord badge

The Discord Flatpak does not show its unread counter on Dash to Dock by default, for two reasons:

1. Electron only sends the badge (a `com.canonical.Unity.LauncherEntry` D-Bus signal) when `XDG_CURRENT_DESKTOP` contains `Unity`. On GNOME it is `GNOME`.
2. Discord sends it as `application://discord`, but the dock only recognizes the Flatpak desktop ID, `application://com.discordapp.Discord.desktop`.

The `discord-badge` module fixes both:

- a Flatpak override sets `XDG_CURRENT_DESKTOP=Unity:GNOME` for Discord;
- `~/.local/bin/discord-badge-bridge.py` (from `files/`) repeats each badge update under the Flatpak ID and clears the badge when Discord exits;
- the user service `discord-badge-bridge.service` runs the bridge with the graphical session.

Restart Discord after the first install. In Discord's notification settings, "Enable Unread Message Badge" must be on; that setting cannot be automated.

This only covers the Flatpak. Another Discord package uses a different `.desktop` name, so `DST_URI` in the bridge must be changed.

To check the signals, run the command below and wait for a new message. Each update should appear twice: once for `application://discord` and once for `application://com.discordapp.Discord.desktop`, with the same `count`. If the badge stops working after a Discord update, use it to see which URI Discord sends and update `SRC_URIS` in the bridge.

```bash
dbus-monitor --session "interface='com.canonical.Unity.LauncherEntry'"
```

To undo it:

```bash
flatpak override --user --reset com.discordapp.Discord
systemctl --user disable --now discord-badge-bridge.service
rm ~/.local/bin/discord-badge-bridge.py ~/.config/systemd/user/discord-badge-bridge.service
systemctl --user daemon-reload
```

`--reset` removes every user override for Discord, including any you added yourself. Restart Discord afterwards.

## Dotfiles

The `dotfiles` module clones [Gabriel-Moya/dotfiles](https://github.com/Gabriel-Moya/dotfiles) to `~/.dotfiles` and runs its `install.sh`, which links the files in the home directory. Keep the folder, because the links lead to it.

When `~/.dotfiles` is already there, the module updates it first. It never discards local work: if Git cannot update the folder, the module shows a warning and installs the dotfiles as they are.

IBus reads `~/.XCompose`, one of the linked files, when it starts. When the module runs inside the desktop session, it restarts IBus; otherwise, log out and log back in.

## Cedilla

On the US international layout (`us+intl` or `us+alt-intl`) with IBus, the GNOME default on Fedora, `'` + `c` types `ć`. The `cedilla` module makes it type `ç` by adding these lines to `~/.XCompose`:

```
include "%L"

<dead_acute> <c> : "ç" ccedilla
<dead_acute> <C> : "Ç" Ccedilla
```

- `include "%L"` loads the default compose table for the locale. Without it, some apps lose every other accent combination. If the file does not have it, the module adds it at the top.
- When the same sequence is defined twice, the last definition wins. The module appends the rules unless they already come after every `include` line and every other definition of the same sequence.
- An existing file keeps its content: the module only adds what is missing, so it can run again without duplicating lines.

IBus reads the file when it starts. When the module runs inside the desktop session, it restarts IBus; otherwise, log out and log back in. Apps that do not use IBus apply the change when reopened.

If `~/.config/ibus/Compose`, `~/.config/gtk-4.0/Compose` or `~/.config/gtk-3.0/Compose` exists, it may be read instead of `~/.XCompose`. The module warns about it; add the same rules to that file.

To undo it, remove those lines from `~/.XCompose` (or delete the file if the module created it) and run `ibus restart`.

## Tests

From your regular user account (not with `sudo`):

```bash
for test in tests/*.sh; do bash "$test"; done
```

The tests use fake commands, temporary home directories and their own D-Bus sessions, so nothing is installed and your settings are not touched. `tests/gnome-favorites.sh` needs the packages from `packages/dnf.txt`, and `tests/flameshot.sh` needs GNOME. GitHub Actions runs the tests and ShellCheck on every pull request (`.github/workflows/tests.yml`).

## Testing in a VM

From Git Bash on the host, with SSH enabled on the VM (`sudo systemctl enable --now sshd`) and a `fedora-vm` entry in `~/.ssh/config`:

```bash
tar -czf - --exclude=.git . | ssh fedora-vm 'rm -rf ~/workstation && mkdir ~/workstation && tar -xzf - -C ~/workstation'
ssh -t fedora-vm 'sudo bash ~/workstation/install.sh'
```

To test the `curl` flow from a pushed branch:

```bash
REF=my-branch bash -c "$(curl -fsSL https://raw.githubusercontent.com/Gabriel-Moya/personal-linux/refs/heads/my-branch/boot.sh)"
```

`REF` chooses what `boot.sh` downloads. It can also be a tag or a commit.

## TODO

- Install the remaining video codecs (`libavcodec-freeworld` and `vlc-plugin-ffmpeg` are already in `packages/dnf.txt`)
- Create directories like `~/dev` to store GitHub projects
- Configure zsh and oh-my-zsh
- Configure window tiling
