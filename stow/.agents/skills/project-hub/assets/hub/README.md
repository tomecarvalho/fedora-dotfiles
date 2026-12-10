# {{PROJECT}} hub

The single source of truth for {{PROJECT}}'s project-wide docs and context, for humans and AI agents: which repos make up the project, how they interact, project-wide rules, and shared agent skills. Each repo documents only itself and points here.

## Setup

Clone the hub and the repos you work on side by side, in one folder:

```sh
git clone {{HUB_REMOTE}} {{HUB}}
# then each repo you need from the table below, next to the hub
```

Then make the shared agent skills available in every cloned repo:

```sh
{{HUB}}/scripts/link-skills.sh
```

Re-run it after pulling the hub or cloning another repo. It links skills into the repos without committing anything there, and never installs them user-wide. It needs symlink support; on Windows, enable Developer Mode and run `git config --global core.symlinks true` first.

## Repos

Generated from [`repos.yaml`](repos.yaml): edit the manifest, then run `scripts/render-registry.sh`.

<!-- project-hub:registry:start -->
<!-- project-hub:registry:end -->

## Contents

- [Architecture](docs/architecture.md): how the repos interact.
- `docs/integrations/`: contracts between repos (APIs, events, shared schemas).
- `docs/workflows/`: procedures that span repos.
- `docs/decisions/`: project-wide decisions.
- `.agents/rules/`: project-wide agent rules, indexed in [AGENTS.md](AGENTS.md).
- `.agents/skills/`: shared agent skills.

## Contributing

- Link into repos; don't copy their docs here. Repo-specific content stays in its repo.
- Add, change or retire a repo in `repos.yaml`, then run `scripts/render-registry.sh`. Mark retired repos `retired`; don't delete them.
- After adding, renaming or removing a shared skill, run `scripts/link-skills.sh --prune`.
