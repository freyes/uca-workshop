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
# secret-tool clear service openrouter. Expose them inside with
# 'just connect openrouter-api-key' / 'just connect github-token'.
setup-secrets:
    #!/bin/sh
    set -eu
    store() {
      if [ -n "$(secret-tool lookup service "$1")" ]; then
        echo "$2 already stored, skipping"
      else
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
# global git config are kept. e.g.: just setup-git --lpid mylid --gerrit me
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
    workshop exec -I dev -- sh -c '
      set -eu
      name=$1 email=$2
      lpid=${3:-}
      gerrit=${4:-}
      [ -n "$lpid" ] \
        || lpid=$(git config --global --get gitubuntu.lpuser) \
        || { echo "setup-git: no --lpid and gitubuntu.lpuser is not set in the workshop" >&2; exit 1; }
      [ -n "$gerrit" ] \
        || gerrit=$(git config --global --get gitreview.username) \
        || { echo "setup-git: no --gerrit and gitreview.username is not set in the workshop" >&2; exit 1; }
      git config --global user.name "$name"
      git config --global user.email "$email"
      git config --global gitubuntu.lpuser "$lpid"
      git config --global url."git+ssh://$lpid@git.launchpad.net/~$lpid/".insteadOf "lpme:"
      git config --global url."git+ssh://$lpid@git.launchpad.net/".insteadOf "lp:"
      git config --global gitreview.username "$gerrit"
      mkdir -p "$HOME/.ssh"
      if ! ssh-keygen -F github.com -f "$HOME/.ssh/known_hosts" >/dev/null 2>&1; then
        ssh-keyscan github.com >> "$HOME/.ssh/known_hosts" 2>/dev/null
        ssh-keygen -F github.com -f "$HOME/.ssh/known_hosts" >/dev/null \
          || { echo "setup-git: fetching the github.com hostkey failed" >&2; exit 1; }
      fi
      echo "git configured: $name <$email>, lp: $lpid, gerrit: $gerrit"
    ' setup-git "$name" "$email" "$lpid" "$gerrit"

# Import the OpenRouter API key inside the workshop from the openrouter
# secret as an opencode 2.x credential (SQLite store; the legacy auth.json
# is ignored): a fixed auth-export template with the secret piped straight
# into 'opencode auth import'.
# Connect the plug first: just connect openrouter-api-key
auth:
    workshop exec -I dev -- sh -c 'key="$(workshopctl get-secret uca-tools.openrouter-api-key)" && printf "[{\"id\":\"cred_openrouter\",\"integrationID\":\"openrouter\",\"label\":\"API key\",\"active\":true,\"value\":{\"type\":\"key\",\"key\":\"%s\"}}]" "$key" | opencode auth import'
