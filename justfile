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

# Re-sync agent config (opencode.jsonc, omo native) from config-files/ into
# the running workshop by re-running the uca-tools setup-project hook (launch
# does it too; also updates omo-ai)
sync-config:
    workshop exec -I dev -- /project/.workshop/uca-tools/hooks/setup-project

# Write the OpenRouter API key inside the workshop from the openrouter
# secret, for both agents: the key file opencode 2.x loads via {file:...} in
# ~/.config/opencode/opencode.jsonc, and omo's ~/.omo/agent/auth.json.
# Connect the plug first: just connect openrouter-api-key
auth:
    workshop exec -I dev -- sh -c 'key="$(workshopctl get-secret uca-tools.openrouter-api-key)" && mkdir -p "$HOME/.local/share/opencode" "$HOME/.omo/agent" && umask 077 && printf "%s" "$key" > "$HOME/.local/share/opencode/openrouter-api-key" && printf "{\"openrouter\":{\"type\":\"api_key\",\"key\":\"%s\"}}" "$key" > "$HOME/.omo/agent/auth.json"'
