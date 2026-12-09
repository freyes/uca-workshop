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

# Write the OpenRouter API key inside the workshop from the openrouter
# secret, to the key file every agent loads via {file:...} in
# ~/.config/opencode/opencode.jsonc.
# Connect the plug first: just connect openrouter-api-key
auth:
    workshop exec -I dev -- sh -c 'key="$(workshopctl get-secret uca-tools.openrouter-api-key)" && mkdir -p "$HOME/.local/share/opencode" && umask 077 && printf "%s" "$key" > "$HOME/.local/share/opencode/openrouter-api-key"'
