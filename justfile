# Workshop helpers. One workshop ("dev"); interface plugs live on the
# in-project uca-tools SDK (see .workshop/uca-tools/sdk.yaml).

# List available recipes
default:
    @just --list

# Launch a workshop, connect the ssh-agent plug, and bind the host's
# ~/.local/share/opencode/memory into the instance, e.g.: just launch dev.
# The remount runs live; a populated source can only be swapped while
# stopped, so fall back to stop -> remount -> start when the host dir
# has data.
launch name:
    workshop launch {{name}}
    workshop connect {{name}}/uca-tools:ssh-agent
    workshop remount {{name}}/uca-tools:memory "$HOME/.local/share/opencode/memory" \
        || { workshop stop {{name}} && workshop remount {{name}}/uca-tools:memory "$HOME/.local/share/opencode/memory" && workshop start {{name}}; }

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

# Import the OpenRouter API key inside the workshop from the openrouter
# secret as an opencode 2.x credential (SQLite store; the legacy auth.json
# is ignored): a fixed auth-export template with the secret piped straight
# into 'opencode auth import'.
# Connect the plug first: just connect openrouter-api-key
auth:
    workshop exec -I dev -- sh -c 'key="$(workshopctl get-secret uca-tools.openrouter-api-key)" && printf "[{\"id\":\"cred_openrouter\",\"integrationID\":\"openrouter\",\"label\":\"API key\",\"active\":true,\"value\":{\"type\":\"key\",\"key\":\"%s\"}}]" "$key" | opencode auth import'
