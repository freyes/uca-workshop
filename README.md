# uca-workshop

Ubuntu Cloud Archive (UCA) packaging environment captured as a
[Workshop](https://ubuntu.com/workshop) definition: `.workshop/dev.yaml`
reproduces the whole toolchain on any Ubuntu (or WSL) host running LXD.

## Quickstart

Requires LXD 6.10+ and the Workshop snap:

```sh
sudo snap install --channel=6/stable lxd   # skip if LXD is already installed
sudo lxd init --auto                        # skip if already initialized
sudo snap install --classic workshop
```

Launch and enter the workshop:

```sh
workshop launch
workshop shell
```

Or use the justfile's `just launch dev`, which also connects the
`ssh-agent` plug, binds the host's opencode memory dir, and configures
git inside the workshop (`just setup-git`, see below — a failure only
warns).

Run one-off commands from outside, or apply definition edits:

```sh
workshop exec -I dev -- lintian --version
workshop refresh
```

## What's inside

| SDK | Channel | Provides |
| --- | --- | --- |
| opencode | 2/stable | opencode AI coding agent |
| orange-dev-tools | latest/edge | sbuild, git-ubuntu, dput, mini-dinstall, mmdebstrap |
| node | 24/stable | node, npx (drives the plugin installer below) |
| orca-storage | latest/edge | Orca desktop/SSH profile and workspace persistence (mount plugs, no tools) |
| orca-remote | latest/edge | headless Orca server; self-persisting profile/workspace mounts + tunnel slot |
| uca-tools | in-project | packaging tools; opencode + oh-my-opencode-slim config, agentic skills; ssh-agent plug |

`uca-tools` is an in-project SDK: its `setup-base` hook
(`.workshop/uca-tools/hooks/setup-base`) apt-installs the UCA packaging
client tools, and its `setup-project` hook installs the
[oh-my-opencode-slim](https://github.com/alvinunreal/oh-my-opencode-slim)
agent orchestration plugin — the npm package that replaced OmO Native
(`omo-ai`) — with `npx --no-tui` (unattended) from the node SDK, and
copies the opencode and plugin configuration from `config-files/` into
`~/.config/opencode/`. The repo's `oh-my-opencode-slim.jsonc` shadows
the installer-generated config, so `config-files/` stays the source of
truth. Edit the hooks to change what gets installed. After editing
`config-files/`, re-sync without a full refresh:

```sh
just sync-config
```

The SDK declares an `ssh-agent` plug, so the host's SSH agent can be used
inside the workshop (keys stay on the host). It is not connected
automatically on a bare `workshop launch`, for security — but
`just launch <name>` connects it right after launching the instance.
Disconnect it on demand via the justfile:

```sh
just connect ssh-agent
just disconnect ssh-agent
```

Disconnect it before letting an autonomous coding agent work in the
workshop.

## Agentic skills

`setup-project` also installs the
[openstack-agentic-skills](https://github.com/canonical/openstack-agentic-skills)
collection (lxd, diagnose-sunbeam, sunbeam-networking, cinder-spec-generator,
plot-fio-results, reviewskill): a shallow clone of the repo at
`~/.config/opencode/openstack-agentic-skills`, symlinked into
`~/.config/opencode/skills/` so every agent — opencode's and the
oh-my-opencode-slim specialists — discovers every skill. The
checkout is derived state — `workshop refresh` hard-resets it to the
tracked ref, so local edits inside it are lost. Override the ref with:

```sh
OPENSTACK_AGENTIC_SKILLS_REF=<branch|tag> workshop launch
```

Fetch failures are non-fatal: an offline refresh keeps the existing
checkout; a failed first clone just warns and the agents run without
these skills.

## opencode plugins

`setup-project` also installs the
[opencode-memory](https://github.com/jadmadi/opencode-memory) plugin
(project memory and session checkpoints) into
`~/.config/opencode/plugins/`, pinned to a tag. Download failures are
non-fatal and keep the existing file. Override the ref with:

```sh
OPENCODE_MEMORY_REF=<tag> workshop launch
```

## opencode memory

The `uca-tools` SDK declares a `memory` mount plug
(`/home/workshop/.local/share/opencode/memory` inside the instance), and
`just launch dev` binds the host's `~/.local/share/opencode/memory`
over it, so the plugin's project memory and session checkpoints survive
`workshop remove`. The bind runs live via `workshop remount` when the
source is empty; with accumulated memory Workshop only swaps it while
stopped, so `just launch` briefly stops the fresh instance. The bind
survives `workshop refresh` by itself.

## Host source dir

The `uca-tools` SDK also declares a `src` mount plug
(`/home/workshop/src` inside the instance). Bind any host directory
over it — an unpacked UCA source tree, a scratch build dir, whatever —
with:

```sh
just mount-src dev <host_dir>
```

The bind runs live via `workshop remount` when the target is empty;
with data on both sides Workshop only swaps it while stopped, so the
recipe falls back to stop -> remount -> start. The bind survives
`workshop refresh` by itself.

## Orca storage

The `orca-storage` SDK (latest/edge) declares three private persistent
mount plugs — `orca-config` (`/home/workshop/.config/orca`, the desktop
and managed SSH profiles), `orca-managed` (`/home/workshop/.orca`) and
`orca-workspaces` (`/home/workshop/orca/workspaces`, the default
workspace dir) — and installs nothing else. Bind the host's
corresponding Orca directories over them with:

```sh
just mount-orca dev
```

`~/.config/orca`, `~/.orca` and `~/orca/workspaces` from the host land
at the plugs' targets inside the workshop, so Orca's profiles and
workspaces survive `workshop remove`. The remounts run live when the
host dirs are empty or missing; populated sources are only swapped
while stopped, so the recipe falls back to a single
stop -> remount -> start cycle. The binds survive
`workshop refresh` by themselves. Add the SDK (a one-time
`workshop refresh`) before the first `just mount-orca`.

## Orca remote server

The `orca-remote` SDK (latest/edge) runs a headless Orca server inside
the workshop (ubuntu@26.04/amd64 revision; matches this workshop's
base). Its `orca-config` (`/home/workshop/.config/orca`) and
`orca-workspaces` (`/home/workshop/orca/workspaces`) mount plugs
auto-connect to `system:mount`, so Workshop allocates host sources for
them — the server profile and default workspaces persist across
`workshop refresh` and `workshop remove` with no remount recipe. The
`orca-remote` tunnel slot serves the API at `127.0.0.1:6768`; connect
an Orca client through it from the host:

```sh
workshop connect dev/orca-remote:orca-remote
```

Note: `orca-remote`'s plugs share names and targets with
`orca-storage`'s. They are distinct plugs (each SDK owns its own), but
both target the same directories inside the workshop — `just
mount-orca` binds the host's Orca dirs over `orca-storage`'s plugs,
while `orca-remote`'s keep their auto-allocated sources. Prefer
`orca-storage` + `just mount-orca` when the host's Orca data should be
the source of truth; drop it from `.workshop/dev.yaml` when the server
inside the workshop owns the data instead.

## opencode authentication

opencode authenticates to OpenRouter with an API key taken from the host
keyring — the key never lives in the repo or the workshop definition.
The keyring must hold exactly one item with the attribute
`service=openrouter`. Store it with:

```sh
just setup-secrets
```

which prompts only for secrets missing from the keyring (also the
GitHub token, below). To rotate, clear the item first
(`secret-tool clear service openrouter`) and re-run.

Expose the key to the workshop and import it as an opencode
credential in one step:

```sh
just enable openrouter
```

opencode 2.x keeps credentials in SQLite
(`~/.local/share/opencode/opencode.db`) — not in config or the legacy
`auth.json`. `just auth openrouter` fetches the secret with
`workshopctl get-secret` inside the workshop and pipes a fixed
auth-export template (the key in place of `XXXX`) into
`opencode auth import`. The stored credential is how opencode and the
oh-my-opencode-slim agents authenticate to OpenRouter; a stored
credential takes precedence over any config `apiKey`.

## GitHub token

`just setup-secrets` also stores the GitHub token (`service=github`)
behind the `github-token` secret plug — `gh` inside the workshop
authenticates with it (the connected ssh-agent plug does not
authenticate gh). Connect the plug and log in:

```sh
just enable github
```

`enable` is `just connect <plug>` plus `just auth <name>`; with no
argument `just auth` authenticates both services at once.

## Git identity and remotes

Configure git inside the workshop from the host identity:

```sh
just setup-git --lpid <LP_ID> --gerrit <gerrit-username>
```

It copies the host's `user.name`/`user.email` into the workshop's
global git config, sets `gitubuntu.lpuser` and the `lp:`/`lpme:` url
aliases (`git+ssh://<LP_ID>@git.launchpad.net/...`), the
`gitreview.username` for gerrit, and adds the github.com hostkey to
`~/.ssh/known_hosts` inside the instance. Both flags are optional:
when omitted, the existing `gitubuntu.lpuser`/`gitreview.username`
from the workshop's global git config are kept, falling back to the
host's global git config — so a bare `just setup-git` re-applies the
host identity and works on a fresh instance. Requires the host git
identity to be set; fails if the github.com hostkey can't be fetched.

`just launch` runs this recipe at the end; a failure only prints a
warning so the launch itself still succeeds.

## CI

`.github/workflows/test-workshop.yml` validates the definitions and
launches the workshop on a fresh runner, asserting every SDK's tooling
is on PATH. Runs on push, PRs, and weekly — orange-dev-tools tracks the
moving `latest/edge` channel, so the environment can break independently
of repo changes.
