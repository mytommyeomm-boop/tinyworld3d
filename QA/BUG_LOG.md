# Bug log

Severity: P0 crash/cannot start · P1 major feature broken · P2 minor malfunction · P3 visual/low priority.

**Status vocabulary:** `Fixed (unverified)` = code changed, never run in Godot. `Verified` is only used when a
CI/engine log proves it. **No entry below is `Verified` yet** because no Godot run has happened
(no engine and no network in the authoring environment).

## Found and fixed in the QA/CI pass

| ID | Sev | Found by | File | Root cause | Fix | Status |
|----|-----|----------|------|------------|-----|--------|
| B-1 | P2 (CI) | Reviewer + grep | `.github/workflows/android-apk.yml` | Import step ended with `\|\| echo "import exit code"`, swallowing Godot's exit code | `set -euo pipefail`, `godot ... \| tee import.log` (pipefail propagates the exit code), then grep for script errors | Fixed (unverified; YAML parses, `grep` shows no `\|\| echo` left) |
| B-2 | P2 (CI) | Reviewer report | same | Reported `continue-on-error: true` on the QA step. **Not present** in the shipped file (`grep` found none); the step used `set +e` but re-exited with Godot's code, so it already failed correctly. It was still fragile | Rewrote with `set -euo pipefail` + `tee`, extra grep for script errors, and `test -s QA/results/test_results.json`; the export step has no `if: always()`, so it is skipped on failure | Hardened (unverified) |
| B-3 | P2 | Writing the touch tests | `scripts/camera/object_manipulator.gd` | `_begin_drag` measured the grab offset at the finger's *current* position (already moved past the tap slop) instead of the touch-down position, so objects lagged/jumped by the slop distance and a short drag could produce no movement | Use `_press_start` for the grab offset | Fixed (unverified); covered by new test "Touch drag moves object with physics" |
| B-4 | P3 | Review | `object_manipulator.gd` | A pressed object freed mid-touch (e.g. by the kill-plane sweep) could be dereferenced | `is_instance_valid` guards in `_process`/`_tap`; `on_removed` clears `_press_obj` | Fixed (unverified) |
| B-5 | P2 | Review | `project.godot`, `sandbox.gd`, `main_menu.gd` | Android Back button quit the app immediately, skipping the auto-save | `application/config/quit_on_go_back=false`; Back in the sandbox opens the "return to menu" confirmation, in the menu it quits | Fixed (unverified) |
| B-6 | P3 | Review | `tests/run_tests.gd` | Physics-timing tests had thin margins (cube dropped 6 m could land before the resume check) and a hung test could hang CI | Drop height 10 m; 240 s watchdog that records a failure, writes results and exits non-zero | Fixed (unverified) |

## Tests added (none weakened or removed)
Touch controls (tap select/deselect, UI blocking, orbit, pinch, long press, physics drag), joint cleanup on
delete/clear/restart (orphan-node checks), restart does not duplicate joint nodes, object limit, slow motion,
save-slot path traversal, plus a populated save round-trip (4 crates, pin + weld links) so link restore is
actually exercised.

## Unverified risks (not bugs yet)
| ID | Area | Risk | How to confirm |
|----|------|------|----------------|
| R-1 | Build | Godot 4.7.2 and the SDK/NDK versions in the workflow may not match what the export needs | CI install/export steps |
| R-2 | Script | Any GDScript typing/API mistake (all code is unrun, written against the Godot 4.x API from memory, not checked against 4.7.2) | `import.log`, "Script parses" tests |
| R-3 | Physics | Spring stiffness/damping and 6DOF spring behaviour are guesses | manual: spring between two crates |
| R-4 | Input | Ray picking from `_input` (direct space state) and touch-vs-UI rectangles on unusual aspect ratios | new touch tests + manual |
| R-5 | Tests | New touch tests assume headless projection puts a crate at screen centre and that panels are laid out after two frames; a failure could be a test assumption rather than a game bug | read `tests.log` before changing code |
