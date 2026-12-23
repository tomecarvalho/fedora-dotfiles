# Extending

Another repository (e.g. a private work layer) can add to these dotfiles without changing them. It keeps this repository at `~/fedora-dotfiles` and adds files through these extension points:

| What                | Extension point                                                                   | Read by                                                                                  |
| ------------------- | --------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| Stow packages       | `util_stow_dir <stow_dir>` in [`stow.sh`](../scripts/utils/stow.sh)               | Same package rules as this repo's `stow/`                                                |
| Install steps       | `util_run_steps`, `util_read_package_list` in [`utils`](../scripts/utils/)        | Source them from the other repo's install scripts                                        |
| Git                 | `~/.gitconfig.local`                                                              | `[include]` in [`.gitconfig`](../stow/home/.gitconfig)                                   |
| Niri                | `~/.config/niri/local.kdl`                                                        | `include optional=true` in [`config.kdl`](../stow/.config/niri/config.kdl)               |
| Hyprland            | `~/.config/hypr/local.lua`                                                        | `require` if present in [`hyprland.lua`](../stow/.config/hypr/hyprland.lua)              |
| Launch groups       | `~/.config/launch-groups/*.yaml`                                                  | Merged with [`config.yaml`](../scripts/dms/launch-groups/config.yaml)                    |
| Obsidian vaults     | `~/.config/obsidian-vaults/*.yaml`                                                | `vaults` appended to [`vaults.yaml`](../scripts/obsidian/vaults.yaml)                    |
| Agent skills        | `~/.agents/skills/<skill>/` (stowed from the other repo's `stow/.agents/`)        | Also linked into `~/.claude/skills/` by `util_stow_dir`                                  |
| Shell aliases       | `~/.private.aliases`                                                              | [`.shellrc`](../stow/home/.shellrc)                                                      |

Stow uses `--no-folding`, so packages from both repositories can share target directories.
