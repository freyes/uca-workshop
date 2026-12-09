# Workshop helpers. One workshop ("dev"); interface plugs live on the
# in-project uca-tools SDK (see .workshop/uca-tools/sdk.yaml).

# List available recipes
default:
    @just --list

# Connect an interface plug, e.g.: just connect ssh-agent
connect plug:
    workshop connect dev/uca-tools:{{plug}}

# Disconnect an interface plug, e.g.: just disconnect ssh-agent
disconnect plug:
    workshop disconnect dev/uca-tools:{{plug}}

# Write ~/.local/share/opencode/auth.json inside the workshop from the
# openrouter secret. Connect the plug first: just connect openrouter-api-key
auth:
    workshop exec -I dev -- sh -c 'mkdir -p "$HOME/.local/share/opencode" && umask 077 && printf "{\"openrouter\":{\"type\":\"api\",\"key\":\"%s\"}}" "$(workshopctl get-secret uca-tools.openrouter-api-key)" > "$HOME/.local/share/opencode/auth.json"'
