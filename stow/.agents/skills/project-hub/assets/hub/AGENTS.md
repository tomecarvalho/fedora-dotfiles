# {{PROJECT}} hub

This repo owns {{PROJECT}}'s project-wide context. The repos it describes are cloned as its siblings (`../<repo>`).

- To find a repo, its purpose, status, owner or clone location, read `repos.yaml`.
- When a task spans repos, read `docs/architecture.md` and the matching files in `docs/integrations/` and `docs/workflows/`.
- Keep repo-specific details in the owning repo; link to them, never copy them here.
- After editing `repos.yaml`, run `scripts/render-registry.sh`. Never edit the blocks it generates.
- After adding, renaming or removing a skill in `.agents/skills/`, run `scripts/link-skills.sh --prune`.
- Shared skills are linked only into the project's repos. Never install them into `~/.agents/skills`, `~/.claude/skills` or any other user-level directory.

## Rules index
