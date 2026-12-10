---
name: "obsidian"
description: "Read and write the user's personal Obsidian vault. Use when asked to read, create or update personal notes, or anything about the user's notes or vault. Other vaults may have their own `obsidian-<vault>` skill; prefer it for that vault."
---

# Obsidian

## Vaults

Vaults live in `~/Documents/obsidian/`. They are plain Markdown folders; edit them with normal file tools.

| Vault      | Path                              | Purpose  |
| ---------- | --------------------------------- | -------- |
| `personal` | `~/Documents/obsidian/personal/`  | Personal |

Other vaults may exist, each with its own skill (e.g. `obsidian-<vault>`). For those, follow that skill instead.

### Picking the vault

Use the first rule that matches:

1. The prompt names a vault. This always wins. If that vault has its own skill, use it.
2. Another `obsidian-<vault>` skill's rules pick its vault (e.g. by current directory or git email): use that skill.
3. Otherwise ask the user. Don't guess.

## `personal` vault

Before writing, look at a recent note of the same kind to match the current style.
