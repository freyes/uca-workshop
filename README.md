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
| uca-tools | in-project | ubuntu-dev-tools, devscripts, lintian, quilt, debhelper |

`uca-tools` is an in-project SDK: its `setup-base` hook
(`.workshop/uca-tools/hooks/setup-base`) apt-installs the UCA packaging
client tools, and its `setup-project` hook copies the opencode and
oh-my-openagent configuration from `config-files/` into
`~/.config/opencode/`. Edit the hooks to change what gets installed.

## CI

`.github/workflows/test-workshop.yml` validates the definitions and
launches the workshop on a fresh runner, asserting every SDK's tooling
is on PATH. Runs on push, PRs, and weekly — orange-dev-tools tracks the
moving `latest/edge` channel, so the environment can break independently
of repo changes.
