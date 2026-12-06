# Test plan

## Automated (run by CI: `godot --headless --path . -s res://tests/run_tests.gd`)
| # | Check | Where |
|---|-------|-------|
| 1 | Project imports without errors | workflow "Import project" (greps import.log) |
| 2 | Every GDScript loads / can instantiate | `_test_scripts` |
| 3 | Main menu + sandbox scenes load | `_test_menu`, `_test_sandbox` |
| 4 | Every catalog object spawns | `_test_sandbox` |
| 5 | Select / rotate / scale / freeze / drag | `_test_sandbox` |
| 6 | Physics runs, pauses, resumes, restarts | `_test_sandbox` |
| 7 | Clone, delete, clear | `_test_sandbox` |
| 8 | Rope, spring, hinge, weld connect; links removed with objects | `_test_sandbox` |
| 9 | Save, load, rename, delete, autosave round-trip | `_test_sandbox` |
| 10 | Corrupt / bad-schema / future-version / partly-invalid saves are rejected safely | `_test_save_system` |
| 11 | No missing scene/resource references; main scene + autoload exist | `_test_resource_refs` |
| 12 | All four worlds build | `_test_worlds` |
| 13 | Android debug APK export succeeds | workflow "Export debug APK" |
| 15 | Touch handlers (tap select/deselect, UI blocking, orbit, pinch zoom, long press, physics drag) driven with synthetic touch events | `_test_sandbox` |
| 16 | Joint cleanup: no orphan beads/joints after delete, clear or restart | `_test_sandbox` |
| 17 | Object limit, slow motion, save-slot path traversal | `_test_sandbox`, `_test_save_system` |
| 14 | Static lint (indentation, brackets, res:// paths) | `tests/static_lint.py` |

CI policy: the QA step has no `continue-on-error`; any failed check, crash, script error or 240 s timeout
fails the job and skips APK export. Logs/results upload with `if: always()`.

Automated tests run headless (dummy renderer, no touch input). They do NOT prove rendering, UI layout or touch feel.

## Manual device checklist (record results in BUILD_REPORT.md; none done yet)
- [ ] App starts in landscape, menu buttons respond
- [ ] SANDBOX / each of the 4 WORLDS opens; lighting differs
- [ ] Spawn one item from each category
- [ ] Drag to move, LIFT, orbit, two-finger pan, pinch zoom
- [ ] Long-press menu appears and each button works
- [ ] CONNECT: rope, spring, hinge, weld between two crates
- [ ] PAUSE/PLAY, RESTART, SLOW
- [ ] Save, quit, reload; rename; delete; CONTINUE from autosave
- [ ] Settings: quality, shadows, FPS 30/60, volume, sensitivity, object limit
- [ ] 100+ objects: frame rate on low and medium quality
- [ ] UI readable and tappable on 16:9 and 20:9 phones
