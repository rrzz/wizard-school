# DMD motion study

This snapshot preserves the December 20 award and transition work separately from the December 19 table. The caption has a fixed 14-dot lane. Its entry takes half of a 400 ms beat. A live amount travels four dots in 100 ms at its authored reveal. An updated jackpot total changes in place. Removing the caption leaves the movie in the same position.

## Rebuild the effects

Run from the repository root with Python 3.11 or later, Pillow and NumPy.

```sh
python -m pip install -r motion/requirements.txt
python motion/tools/render.py
```

The renderer reads the two included RGBA exposures. It verifies and writes nine 40-frame animated GIFs and 216 transparent PNG frames to `motion/build/hp-display/scenes/`. Each outgoing and incoming pair shares a 24-frame trajectory. The player uses native FlexDMD actions and precomputed artwork.

To regenerate the exposures, use Node.js with npm and Chrome. On installations outside the default Windows Chrome location, set the CHROME environment variable to the browser executable.

```sh
cd motion/dmd-studio/transition-lab/three
npm ci --ignore-scripts
node bake.mjs --clock
```

The bake uses a short-lived loopback WebGL worker. The timing comes from a single beat phase. The glow travels along a curve, pauses at the handoff and withdraws as the next award appears.

## Integration status

- `tools/dmd_awards.vbs` contains the award logic, fixed film bounds and caption actions. `tools/film_lane.py` contains the scene generator hook. The Pass 3 generator calls `actors = seat_actor(actors, scene["id"])` after substituting the scene clip path.
- `tools/dmd_transitions.py` supplies the asset generator and compiles the CinemaGI schedule from the full project's cue files. `tools/dmd_transitions.vbs` handles playback.
- The full Pass 3 table generator, CinemaGI TOML tracks and the `test_rules` simulator are not part of this recovery. The Windows integration test `tools/test_dmd_transitions.py` requires that source checkout and FlexDMD. Do not substitute the individual VBS modules for the table's complete script.

The pre-recovery table completed 20 controlled VPX cases with 38 matching awards. The recovered renderer was separately tested by baking the two layers and validating the 225 outputs. The newer integrated table binary has not been recovered here.
