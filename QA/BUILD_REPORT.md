# Build report (QA/CI pass)

**Godot engine run: NONE. Automated QA run: NONE. APK exported: NO. Tested on a device: NO.**
Nothing in this report is a pass result from Godot.

## Why nothing could be run here
- `which godot` → not found; `curl https://github.com/godotengine/godot/releases` → no response (network disabled).
- So `godot --import`, `tests/run_tests.gd` and the Android export could not be executed in this environment.

## What was actually checked
| Check | Result | Evidence |
|-------|--------|----------|
| `python3 tests/static_lint.py` (indentation, bracket balance, `res://` paths) | PASS | ran locally, printed `static lint OK` |
| Workflow YAML parses; step list/conditions inspected | PASS | parsed with PyYAML |
| `grep` for `continue-on-error`, `\|\| echo`, `set +e` in the workflow | none present | grep output |
| Godot import / script parse | NOT RUN | |
| `tests/run_tests.gd` (54 `_check` call sites; some loop, so more results at runtime) | NOT RUN | |
| Android debug APK export | NOT RUN | |
| Manual device testing | NOT DONE | |

## How to get real results
Push to `main`. The run's **Summary** lists failed tests; the `build-logs-and-qa-results` artifact holds
`QA/logs/import.log`, `tests.log`, `export_debug.log` and `QA/results/test_results.json` (uploaded even on
failure). Replace this report's table with those numbers. Do not mark anything verified until the logs show it.
