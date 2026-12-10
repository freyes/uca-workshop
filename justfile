# Workshop helpers. One workshop ("dev"); interface plugs live on the
# in-project uca-tools SDK (see .workshop/uca-tools/sdk.yaml).

# Pass recipe arguments to shebang scripts as "$@"
set positional-arguments := true

# List available recipes
default:
    @just --list

# Launch a workshop, connect the ssh-agent plug, bind the host's
# ~/.local/share/opencode/memory into the instance, and configure git
# (see setup-git), e.g.: just launch dev. The remount runs live; a
# populated source can only be swapped while stopped, so fall back to
# stop -> remount -> start when the host dir has data. A setup-git
# failure only warns — finish the git config by hand with
# 'just setup-git --lpid <LP_ID> --gerrit <gerrit-username>'.
launch name:
    workshop launch {{name}}
    workshop connect {{name}}/uca-tools:ssh-agent
    workshop remount {{name}}/uca-tools:memory "$HOME/.local/share/opencode/memory" \
        || { workshop stop {{name}} && workshop remount {{name}}/uca-tools:memory "$HOME/.local/share/opencode/memory" && workshop start {{name}}; }
    just setup-git \
        || echo "warning: 'just setup-git' failed; git inside the workshop is not configured — run: just setup-git --lpid <LP_ID> --gerrit <gerrit-username>" >&2

# Bind a host source dir over /home/workshop/src inside the workshop,
# e.g.: just mount-src dev ~/code/uca. The remount runs live; a
# populated source can only be swapped while stopped, so fall back to
# stop -> remount -> start when the host dir has data.
mount-src name host_dir:
    workshop remount {{name}}/uca-tools:src "{{host_dir}}" \
        || { workshop stop {{name}} && workshop remount {{name}}/uca-tools:src "{{host_dir}}" && workshop start {{name}}; }

# Bind the host's Orca dirs over the orca-storage SDK's mount plugs,
# e.g.: just mount-orca dev. Host ~/.config/orca, ~/.orca and
# ~/orca/workspaces land at the plugs' targets inside the workshop, so
# Orca's desktop/SSH profiles and its default workspaces persist across
# workshop remove. Remounts run live; populated sources can only be
# swapped while stopped, so on failure fall back to one
# stop -> remount -> start cycle for all three.
mount-orca name:
    #!/bin/sh
    set -eu
    mounts='orca-config:.config/orca orca-managed:.orca orca-workspaces:orca/workspaces'
    rc=0
    for m in $mounts; do
      plug=${m%%:*}
      path=${m#*:}
      workshop remount "{{name}}/orca-storage:$plug" "$HOME/$path" || rc=1
    done
    if [ "$rc" -ne 0 ]; then
      workshop stop "{{name}}"
      for m in $mounts; do
        plug=${m%%:*}
        path=${m#*:}
        workshop remount "{{name}}/orca-storage:$plug" "$HOME/$path"
      done
      workshop start "{{name}}"
    fi

# Connect an interface plug, e.g.: just connect ssh-agent
connect plug:
    workshop connect dev/uca-tools:{{plug}}

# Disconnect an interface plug, e.g.: just disconnect ssh-agent
disconnect plug:
    workshop disconnect dev/uca-tools:{{plug}}

# Re-sync agent config (opencode.jsonc, oh-my-opencode-slim.jsonc) from
# config-files/ into the running workshop by re-running the uca-tools
# setup-project hook (launch does it too)
sync-config:
    workshop exec -I dev -- /project/.workshop/uca-tools/hooks/setup-project

# Save the workshop secrets in the host keyring, prompting for each
# missing value: the OpenRouter API key and the GitHub token. Already
# stored secrets are skipped; to rotate, clear the item first, e.g.:
# secret-tool clear service openrouter. Connect and import them inside
# with 'just enable openrouter' / 'just enable github'.
setup-secrets:
    #!/bin/sh
    set -eu
    store() {
      if [ -n "$(secret-tool lookup service "$1")" ]; then
        echo "$2 already stored, skipping"
      else
        echo "$2 not stored yet: you will be prompted for it"
        secret-tool store --label="$2" service "$1"
      fi
    }
    store openrouter 'OpenRouter API key'
    store github 'GitHub token'

# Configure git inside the workshop from the host identity: copy the
# host's user.name/user.email, set the git-ubuntu Launchpad user and
# lpme:/lp: url aliases (--lpid), the gerrit username (--gerrit), and
# the github.com hostkey. --lpid/--gerrit are optional: when omitted,
# the existing gitubuntu.lpuser/gitreview.username from the workshop's
# global git config are kept, falling back to the host's global git
# config — a fresh instance has no git config of its own.
# e.g.: just setup-git --lpid mylid --gerrit me
setup-git *args:
    #!/bin/sh
    set -eu
    lpid=
    gerrit=
    while [ $# -gt 0 ]; do
      case "$1" in
        --lpid) lpid=${2?--lpid needs a value}; shift 2 ;;
        --gerrit) gerrit=${2?--gerrit needs a value}; shift 2 ;;
        *) echo "setup-git: unknown argument: $1" >&2; exit 2 ;;
      esac
    done
    name=$(git config --global --get user.name) \
      || { echo "setup-git: host git user.name is not set" >&2; exit 1; }
    email=$(git config --global --get user.email) \
      || { echo "setup-git: host git user.email is not set" >&2; exit 1; }
    host_lpid=$(git config --global --get gitubuntu.lpuser) || host_lpid=
    host_gerrit=$(git config --global --get gitreview.username) || host_gerrit=
    workshop exec -I dev -- sh -c '
      set -eu
      name=$1 email=$2
      lpid=${3:-}
      gerrit=${4:-}
      host_lpid=$5
      host_gerrit=$6
      [ -n "$lpid" ] || lpid=$(git config --global --get gitubuntu.lpuser || true)
      [ -n "$lpid" ] || lpid=$host_lpid
      [ -n "$lpid" ] \
        || { echo "setup-git: no --lpid and no gitubuntu.lpuser in the workshop or on the host" >&2; exit 1; }
      [ -n "$gerrit" ] || gerrit=$(git config --global --get gitreview.username || true)
      [ -n "$gerrit" ] || gerrit=$host_gerrit
      [ -n "$gerrit" ] \
        || { echo "setup-git: no --gerrit and no gitreview.username in the workshop or on the host" >&2; exit 1; }
      git config --global user.name "$name"
      git config --global user.email "$email"
      git config --global gitubuntu.lpuser "$lpid"
      git config --global url."git+ssh://$lpid@git.launchpad.net/~$lpid/".insteadOf "lpme:"
      git config --global url."git+ssh://$lpid@git.launchpad.net/".insteadOf "lp:"
      git config --global gitreview.username "$gerrit"
      mkdir -p "$HOME/.ssh"
      if ! ssh-keygen -F github.com -f "$HOME/.ssh/known_hosts" >/dev/null 2>&1; then
        ssh-keyscan github.com 2>/dev/null | cat >> "$HOME/.ssh/known_hosts"
        ssh-keygen -F github.com -f "$HOME/.ssh/known_hosts" >/dev/null \
          || { echo "setup-git: fetching the github.com hostkey failed" >&2; exit 1; }
      fi
      echo "git configured: $name <$email>, lp: $lpid, gerrit: $gerrit"
    ' setup-git "$name" "$email" "$lpid" "$gerrit" "$host_lpid" "$host_gerrit"

# Authenticate a service whose secret plug is already connected:
# import the GitHub token into gh, or the OpenRouter API key into
# opencode's SQLite credential store (the legacy auth.json is ignored).
# With no argument, authenticate both, e.g.: just auth
auth name='':
    #!/bin/sh
    set -eu
    if [ -z "{{name}}" ]; then set -- github openrouter; else set -- "{{name}}"; fi
    for service do
      case "$service" in
        github)
          workshop exec -I dev -- sh -c \
            'workshopctl get-secret uca-tools.github-token | gh auth login --with-token' ;;
        openrouter)
          workshop exec -I dev -- sh -c 'key="$(workshopctl get-secret uca-tools.openrouter-api-key)" && printf "[{\"id\":\"cred_openrouter\",\"integrationID\":\"openrouter\",\"label\":\"API key\",\"active\":true,\"value\":{\"type\":\"key\",\"key\":\"%s\"}}]" "$key" | opencode auth import' ;;
        *)
          echo "usage: just auth [github|openrouter]" >&2
          exit 64 ;;
      esac
    done

# Connect a service's secret plug and authenticate it, e.g.:
# just enable github
enable name:
    #!/bin/sh
    set -eu
    case "{{name}}" in
      github) plug=github-token ;;
      openrouter) plug=openrouter-api-key ;;
      *)
        echo "usage: just enable (github|openrouter)" >&2
        exit 64 ;;
    esac
    just connect "$plug"
    just auth "{{name}}"
