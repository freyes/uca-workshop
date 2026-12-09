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

# Re-sync opencode.jsonc and omo.json from config-files/ into the running
# workshop by re-running the uca-tools setup-project hook (launch does it too)
sync-config:
    workshop exec -I dev -- /project/.workshop/uca-tools/hooks/setup-project

# Write ~/.local/share/opencode/openrouter-api-key inside the workshop from
# the openrouter secret. opencode 2.x loads it via the {file:...} reference in
# ~/.config/opencode/opencode.jsonc (copied from config-files/ at launch).
# Connect the plug first: just connect openrouter-api-key
auth:
    workshop exec -I dev -- sh -c 'mkdir -p "$HOME/.local/share/opencode" && umask 077 && workshopctl get-secret uca-tools.openrouter-api-key > "$HOME/.local/share/opencode/openrouter-api-key"'
