# AGENTS.md

Canonical Workshop project: Ubuntu Cloud Archive (UCA) packaging environment.
The dev workshop (`.workshop/dev.yaml`) installs opencode, orange-dev-tools
(latest/edge), and the in-project `uca-tools` SDK (`.workshop/uca-tools/`).

## Commands

- `workshop list` — parse-check the definitions
- `workshop launch --verbose` — build the workshop (runs all SDK hooks)
- `workshop exec -I dev -- <cmd>` — run a command inside the workshop
- `just connect ssh-agent` — connect the host SSH agent to the workshop
- `just sync-config` — re-sync agent config (opencode + oh-my-opencode-slim) into the workshop
- `just auth` — write the OpenRouter API key file (opencode + oh-my-opencode-slim) from the secret
- CI: `.github/workflows/test-workshop.yml` (static checks + full launch)

## Conventions

- Terse is better than verbose — code, docs, messages.

### Commit messages

- Summary line: 50 characters or fewer, single paragraph.
- Body: separated from the summary by a blank line; explains motivation, context, and details.
- Trailers: metadata lines at the bottom.
- State why the change is being made.
- Sign off every commit with `--signoff`.
- Credit assistance with a trailer: `Assisted-by: <harness> (<model>)`.
- Semantic commit types: `feat:`, `fix:`, `ci:`, ...

## Do not commit

- `.omo/` and `.workshop.lock` are machine-local state.
