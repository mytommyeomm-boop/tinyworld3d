# TinyWorld 3D — Android physics sandbox (Godot, GDScript)

Original 3D toy sandbox: spawn characters and objects, drag them around, join them with ropes / springs /
hinges / welds, pause, restart, slow down time, save and load worlds. Touch-first, offline, Mobile renderer.

> **Status: MVP source, NOT yet built or run.** It was written without access to the Godot engine, so nothing
> has been compiled, tested or installed on a device yet. The first GitHub Actions run is the first real test.
> See `QA/BUILD_REPORT.md` and `QA/BUG_LOG.md`.

## Put it on GitHub and get the APK

1. Create a new empty GitHub repository (branch `main`).
2. Unzip this archive and upload **the contents** (the folder that contains `project.godot`) to the repo root:
   - Git: `git init -b main && git add . && git commit -m "TinyWorld 3D MVP" && git remote add origin <repo-url> && git push -u origin main`
   - Or on github.com: *Add file → Upload files* (make sure the hidden `.github` folder is included).
3. Open the **Actions** tab → workflow **Android APK**. It runs automatically on every push to `main`;
   you can also press **Run workflow**.
4. When it finishes, open the run → **Artifacts** → download **`tinyworld-debug-apk`** (contains `tinyworld-debug.apk`).
   Logs and test results are always uploaded as **`build-logs-and-qa-results`**, even when the build fails.
5. Copy the APK to your phone and install it (allow "install unknown apps").

If the run fails, download the logs artifact and read `QA/logs/import.log`, `tests.log`, `export_debug.log`.

### Godot version
The workflow downloads Godot `4.7.2-stable` (`GODOT_VERSION` at the top of `.github/workflows/android-apk.yml`).
If that download fails, set it to a stable version that exists. Android SDK package versions in the "Install
Android SDK packages" step may also need adjusting to what that Godot version requires.

### Signed release build (optional)
Add repository secrets `ANDROID_KEYSTORE_BASE64` (base64 of your keystore), `ANDROID_KEYSTORE_ALIAS`,
`ANDROID_KEYSTORE_PASSWORD`, then run the workflow manually with **release = true**. Never commit keystores
(`.gitignore` blocks them). Debug builds use a throw-away keystore generated in CI.

## How to play
- **LIBRARY** (left): pick a category, tap an item to spawn it near the camera focus.
- **Drag an object** to move it (physics-aware: it is pulled by velocity, not teleported). **LIFT** tool drags up/down.
- **One finger on empty space** orbits; **two fingers** pan and pinch-zoom. **CAMERA** resets the view.
- **Tap** selects. Bottom bar: TURN-/TURN+/TILT, SIZE-/SIZE+, FREEZE/THAW, CLONE, DELETE, BOOST (vehicles).
- **Long-press** an object for a quick menu (freeze, clone, delete, focus camera).
- **CONNECT** tool: choose ROPE / SPRING / HINGE / WELD, tap object A, then object B.
- Right column: PAUSE/PLAY, RESTART (objects return to where you last placed them), SLOW (1x/0.5x/0.25x),
  CAMERA, SAVE/LOAD (save, load, rename, delete), CLEAR (confirm), MENU (confirm, auto-saves).
- Auto-save runs every 30 s and when the app is paused; **CONTINUE** on the main menu loads it.

## Project layout
```
project.godot, export_presets.cfg, icon.svg
scenes/            main_menu.tscn, sandbox.tscn (thin scenes; UI/3D are built in code)
scripts/core/      settings (autoload), sandbox (wiring), spawn_manager, object_catalog, save_manager, world_builder
scripts/objects/   sandbox_object (one spawned rigid body)
scripts/physics/   physics_manager (play/pause/restart/slow), joint_manager (rope/spring/hinge/weld)
scripts/camera/    camera_controller, object_manipulator (all touch input)
scripts/ui/        main_menu, sandbox_ui, saves_panel, ui_dialogs, ui_theme
tests/             run_tests.gd (headless Godot QA), static_lint.py
QA/                TEST_PLAN.md, BUG_LOG.md, BUILD_REPORT.md, logs/, results/
.github/workflows/ android-apk.yml
```
All visuals are procedural (primitive meshes, generated sounds), so there are no binary assets.

## Adding objects
Add one `_add("my_id", "Name", "Category", [parts...], {mass, bounce, friction, frozen, gravity, behavior})`
call in `scripts/core/object_catalog.gd`. It appears in the library, saves and loads automatically.
Behaviors: `"fan"` (pushes bodies in front of it), `"vehicle"` (shows BOOST).

## Known limitations (MVP)
- Not yet verified by an engine run or on a device (see QA reports).
- Characters are single rigid toys; ragdoll skeleton is on the backlog.
- Vehicles are rigid toys with a BOOST push, not wheeled vehicles.
- Object pooling is not implemented (objects are cheap primitives, materials are shared).
- Spring stiffness/damping and rope bead count are first guesses and need tuning on a device.
- Settings take effect for the next sandbox session for shadows (set when a world is built).
