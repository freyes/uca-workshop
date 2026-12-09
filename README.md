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
| uca-tools | in-project | packaging tools; opencode + omo config, agentic skills; ssh-agent plug |

`uca-tools` is an in-project SDK: its `setup-base` hook
(`.workshop/uca-tools/hooks/setup-base`) apt-installs the UCA packaging
client tools, and its `setup-project` hook installs OmO Native — the
standalone `omo` command, which oh-my-openagent moved to when the
opencode-plugin edition ended with opencode 2.x ([migration
guide](https://github.com/code-yeongyu/oh-my-openagent/blob/dev/docs/guide/migrating-from-opencode.md))
— copies the opencode and omo configuration from `config-files/` into
`~/.config/opencode/` and `~/.omo/`, and installs the agentic skills
listed below. Edit the hooks to change what gets installed. After
editing `config-files/`, re-sync without a full refresh:

```sh
just sync-config
```

The SDK declares an `ssh-agent` plug, so the host's SSH agent can be used
inside the workshop (keys stay on the host). It is not connected
automatically, for security — connect and disconnect it on demand via the
justfile:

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
`~/.config/opencode/skills/` and `~/.omo/agent/skills/` so both opencode
and omo discover every skill. The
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

## opencode authentication

opencode authenticates to OpenRouter with an API key taken from the host
keyring — the key never lives in the repo or the workshop definition.
The keyring must hold exactly one item with the attribute
`service=openrouter` (to rotate it, replace the value of that item):

```sh
secret-tool store --label='OpenRouter API key' service openrouter
```

Expose the key to the workshop, then write the API key file:

```sh
just connect openrouter-api-key
just auth
```

`just auth` fetches the secret with `workshopctl get-secret` inside the
workshop and writes it with mode 600 to two files: the key file opencode
2.x reads via the `{file:...}` reference in
`~/.config/opencode/opencode.jsonc` (opencode 2.x does not use
`auth.json`), and omo's `~/.omo/agent/auth.json`.

## CI

`.github/workflows/test-workshop.yml` validates the definitions and
launches the workshop on a fresh runner, asserting every SDK's tooling
is on PATH. Runs on push, PRs, and weekly — orange-dev-tools tracks the
moving `latest/edge` channel, so the environment can break independently
of repo changes.
