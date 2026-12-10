<!-- project-hub:start -->
## Project hub

This repo is part of {{PROJECT}}. Its project-wide context lives in the hub at `../{{HUB}}` ({{HUB_REMOTE}}): the other repos and where they are cloned, how they interact, project-wide rules and shared skills. This file and `.agents/` describe only this repo.

- Before a task that involves another repo or project-wide behaviour, read `../{{HUB}}/AGENTS.md`.
- If `../{{HUB}}` is missing, tell the user to clone it (`git clone {{HUB_REMOTE}} ../{{HUB}}`). Don't guess about other repos.
- Shared skills live in `../{{HUB}}/.agents/skills/`. If they aren't in `.agents/skills/` here, read them from the hub and tell the user to run `../{{HUB}}/scripts/link-skills.sh`.
<!-- project-hub:end -->
