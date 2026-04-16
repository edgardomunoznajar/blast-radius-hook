# blast-radius-hook

A Claude Code hook that blocks the agent from ending its turn when it leaves uncovered callers behind. Parses the git diff for public symbols, greps the codebase for callers, checks JaCoCo XML for real coverage, and gates the Stop event. The agent either fixes the callers, adds a test, or explicitly opts out.

## What it does

The hook fires twice per edit cycle:

1. **PostToolUse** (Edit/Write/NotebookEdit): advisory. Prints which symbols were touched and whether their callers have test coverage. Does not block.
2. **Stop**: blocking. If any touched symbol has callers with zero test coverage, the hook returns exit 2 and the agent cannot end its turn. The agent must resolve each UNCOVERED row or include `[no-blast-check]` in its message to opt out.

The four-step pipeline:

```
git diff → extract public symbols → grep callers → check coverage → gate Stop
```

Supports Java/Kotlin (public methods), Python (top-level def/class), and TypeScript/JavaScript (exports).

## Install

```bash
git clone https://github.com/edgardomunoznajar/blast-radius-hook.git
cd blast-radius-hook
chmod +x install.sh
./install.sh
```

Or manually: copy `blast-radius-check.sh` to `~/.claude/hooks/` and add the hook entries from `settings-hooks.json` to your `~/.claude/settings.json`.

## Settings

Add these to `~/.claude/settings.json`:

```json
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
```

## Example output

After the agent edits a Java method:

```
## Public symbols touched

| Symbol | Kind | Defined in | Callers (non-test) | Test refs | Coverage | Status |
|---|---|---|---:|---:|---|---|
| `findNearestByEmbedding` | java-method | SearchService.java | 4 | 1 | partial (3/7) | covered |
| `buildRiskSurface` | java-method | RiskSurfaceService.java | 2 | 0 | UNCOVERED (0/12) | UNCOVERED |

## Summary

- Symbols inspected: 2
- UNCOVERED callers: 1
- Compile: OK
- JaCoCo: loaded (fresh)
```

On PostToolUse this is advisory context. On Stop, the 1 UNCOVERED caller blocks the agent until resolved.

## Escape hatch

Include `[no-blast-check]` anywhere in the agent's closing message. The opt-out is visible in the conversation transcript, so it's auditable. No silent misses.

## Modes

| Mode | Trigger | Blocks? |
|---|---|---|
| `postedit` | PostToolUse (Edit/Write/NotebookEdit) | No |
| `stop` | Stop event | Yes, if UNCOVERED callers exist |
| `manual` | CLI: `./blast-radius-check.sh manual` | No (prints report) |
| `query <symbol>` | CLI: `./blast-radius-check.sh query findNearest` | No (prints callers) |

## Coverage sources

1. **JaCoCo XML** (Java/Kotlin): reads `app/build/reports/jacoco/test/jacocoTestReport.xml` for real per-method line coverage. Override the path with `JACOCO_XML_OVERRIDE`. Warns if the report is older than 1 hour.
2. **Grep fallback** (all languages): when JaCoCo is unavailable, infers coverage by checking whether any file in a test directory references the symbol. Less accurate but works for Python and TypeScript.

## Compile check

On Stop (or when the agent includes `[blast-compile]`), the hook runs a compile check:

- **Java/Kotlin**: `./gradlew :app:compileJava` (60s timeout)
- **Python**: `uv run python -m compileall` (30s timeout)
- **TypeScript**: `npx tsc --noEmit` (60s timeout)

Compile failure also blocks Stop. Compile timeout warns but does not block.

## Design decisions

**User-level, not project-level.** The hook lives in `~/.claude/hooks/` and fires across every project. No per-repo configuration needed.

**Project-agnostic.** Detects language from file extensions. No framework assumptions beyond the compile check paths, which are easy to edit.

**Read-only.** The hook never modifies project source. It only writes to `.claude/blast-radius-logs/`, which it auto-gitignores.

**Fail-open.** Tooling failures (JaCoCo parse errors, compile timeouts) warn but never trigger exit 2. Only real UNCOVERED rows block.

**Fast on edit, thorough on stop.** The PostToolUse pass skips compilation. Under 2 seconds at p90. The Stop pass adds compilation when available.

**No infinite loops.** Reads `stop_hook_active` from the payload JSON. If Claude Code is already processing a Stop-hook continuation, the hook exits immediately.

## Why this exists

An AI coding agent was asked to fix a broken jurisdiction filter in a Spring Boot service. Four call sites needed the same one-line change. The agent patched one and moved on.

CI passed. The test suite didn't cover the jurisdiction parameter, so three broken call sites shipped to production. Six hours later a user clicked the jurisdiction dropdown and got nothing.

A second agent session opened the same file later that day. The method had a JavaDoc comment: "returns 0 rows in practice, use the new method." The agent used the broken one anyway.

Coding agents optimise for the task they're given. They don't think about blast radius. You can put blast radius checks in the system prompt. The agent forgets. Project rules get followed 80% of the time. A reviewer agent hallucinates approval. Three layers of defence, all soft.

Prompts are suggestions. Hooks are mechanisms.

## Requirements

- Claude Code with hooks support
- `bash`, `grep`, `git`, `jq`
- Python 3 (for JaCoCo parsing and transcript reading)
- Optional: JaCoCo XML report for real coverage data

## License

MIT
