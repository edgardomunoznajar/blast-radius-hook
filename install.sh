#!/usr/bin/env bash
#
# install.sh — copy blast-radius-check.sh into ~/.claude/hooks/
# and merge hook config into ~/.claude/settings.json.
#
set -euo pipefail

HOOK_DIR="$HOME/.claude/hooks"
SETTINGS="$HOME/.claude/settings.json"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HOOK_SRC="$SCRIPT_DIR/blast-radius-check.sh"

mkdir -p "$HOOK_DIR"
cp "$HOOK_SRC" "$HOOK_DIR/blast-radius-check.sh"
chmod +x "$HOOK_DIR/blast-radius-check.sh"
echo "Installed blast-radius-check.sh to $HOOK_DIR/"

# Merge hook entries into settings.json if not already present.
if [ ! -f "$SETTINGS" ]; then
    cat > "$SETTINGS" <<'JSON'
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Edit|Write|NotebookEdit",
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/blast-radius-check.sh postedit"
          }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/blast-radius-check.sh stop"
          }
        ]
      }
    ]
  }
}
JSON
    echo "Created $SETTINGS with hook config."
else
    echo ""
    echo "settings.json already exists at $SETTINGS."
    echo "Add these hook entries manually if not already present:"
    echo ""
    cat "$SCRIPT_DIR/settings-hooks.json"
    echo ""
fi

echo ""
echo "Done. The hook will fire on every Edit/Write and block Stop when"
echo "UNCOVERED callers exist. Use [no-blast-check] in your message to opt out."
