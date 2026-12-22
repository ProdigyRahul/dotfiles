# dotfiles

My Linux desktop and terminal config: [Omarchy](https://omarchy.org) 4.6 (Arch + Hyprland), with the Omarchy shell for the bar and dock.

Packages and services are in [mylinuxsetup](https://github.com/ProdigyRahul/mylinuxsetup).

## What's in here

| Directory | Tool | Goes to |
|-----------|------|---------|
| `hypr/` | Hyprland (Lua config), hyprsunset | `~/.config/hypr/` |
| `omarchy/` | Omarchy shell: bar, dock, plugins, hooks | `~/.config/omarchy/` |
| `ghostty/` | Ghostty terminal | `~/.config/ghostty/` |
| `foot/` | foot terminal | `~/.config/foot/` |
| `alacritty/` | Alacritty terminal | `~/.config/alacritty/` |
| `bash/` | Bash (`bashrc`) | `~/.bashrc` |
| `starship/` | Starship prompt | `~/.config/starship.toml` |
| `tmux/` | tmux | `~/.config/tmux/` |
| `nvim/` | Neovim (LazyVim, as Omarchy ships it) | `~/.config/nvim/` |
| `mise/` | Java, Node, pnpm and bun versions | `~/.config/mise/` |
| `git/` | Git | `~/.config/git/` |
| `lazygit/` | Lazygit | `~/.config/lazygit/` |
| `btop/` | btop | `~/.config/btop/` |

My own Neovim config is a separate repo: [dotvim](https://github.com/ProdigyRahul/dotvim).

## Install

On an Omarchy machine, back up what is already there, then copy what you want:

```bash
git clone https://github.com/ProdigyRahul/dotfiles.git ~/dotfiles
cd ~/dotfiles

cp -r hypr omarchy ghostty foot ~/.config/
cp bash/bashrc ~/.bashrc

hyprctl reload
omarchy restart shell
```

Copy rather than symlink: Omarchy rewrites some of these files itself, such as `omarchy/shell.json`.

Change these to your own: the name and email in `git/config`, and the monitor models below.

## Notes

### Workspaces

Two monitors, matched by model rather than by port:

| Keys | Monitor |
|------|---------|
| `SUPER + 1-5` | main (MSI MAG 255F) |
| `SUPER + 6-0` | second (MSI MP225) |

They work from either screen. `SHIFT` takes the focused window along, and `SHIFT + ALT` sends it without following. The bar on each screen shows its own five. The models are set in two places: `SCREENS` in `hypr/bindings.lua` and `secondScreen` in `omarchy/plugins/rahul.workspaces/Workspaces.qml`.

Omarchy keeps which side each monitor is on outside `~/.config`. To put the main one on the left:

```bash
omarchy-hyprland-monitor-layout DP-1=0x0 HDMI-A-1=1920x0
```

### Shell plugins

| Plugin | What it does |
|--------|--------------|
| `rahul.dock` | The dock, with a dot under each running app: one per window up to three, in the accent color when focused |
| `rahul.workspaces` | The bar's workspace numbers, split between the two screens |
| `rahul.tray` | The system tray |
| `rahul.sysstats` | CPU, memory, GPU and network speed in the bar |

The first three are changed copies of Omarchy 4.6.1's own, so Omarchy updates don't reach them. `omarchy plugin disable <id>` goes back to the original. Omarchy is MIT licensed; its notice is in `omarchy/LICENSE.omarchy`.

### bash

- `cc` starts Claude Code without permission prompts (it hides the C compiler in interactive shells)
- `use_java17` and `use_java_latest` switch Java for the current shell
- Android SDK tools are on the `PATH`
