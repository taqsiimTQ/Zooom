# ZoooM with godot now

Open `project.godot` in Godot 4.7 and press F5. For a fresh checkout from the command line, run `godot --headless --import` once, then `godot`.

## Controls

- Move with WASD and look with the mouse.
- Press Space to jump or jump off a wall. Tap for a small hop, hold for a full jump. Press Ctrl while running to slide with a short speed boost, or while slow to crouch.
- Hold W beside a wall while airborne to wall-run. Shift climbs and Ctrl descends.
- Hold the left mouse button when the dot turns red (within 60 m) to pull yourself toward that point with gravity. Release to let go and keep your speed.
- Click the right mouse button when the dot turns into a pink ring (aiming at any nearby surface, including the floor) to blast yourself away from it.
- Hold E on a floating wall part and move it with the mouse. It snaps into the glowing outline when it gets close. Let go early and it floats back.
- Press R to restart the run.
- Press Esc to abandon a run and return to the menu.

Reach the goal as fast as possible. The game shows your final time and restarts the same course after ten seconds. Choose Exit to return to the menu instead.

## Editing the port

- Large files (textures, sounds, models) use [Git LFS](https://git-lfs.com). Install it and run `git lfs install` before cloning.
- `main.tscn` and `main.gd` manage the menu, audio, clock, platform movement, and run transitions.
- `level_1.tscn` contains the converted Unity course, collision shapes, triggers, and platform waypoints. Edit this scene to change the course. Run the project with F5 to play it.
- `levels/course_03/level_3.tscn` is the spaceship course that starts first. Its materials are in `assets/materials/ship`.
- `ui/menu_screen.gd` draws the menu, and `levels/course_03/sensor_door.gd` runs the automatic doors.
- `player/player_audio.gd` plays the player's sounds. All sounds except `Re_Zero.mp3` were generated for this project and are in `assets/sfx`.
- `player.tscn` and `player.gd` contain the character, camera, movement, and grapple. Physics use Godot's CharacterBody3D and a spring calculation. Timing and momentum can differ from Unity.
- The two enabled Unity build scenes were ported. The standalone Unity test scenes are outside the game build.

Original ZoooM team: Abdallah Kassem Hassan, Hesham Mahmoud Abdelsalam, and Mohamed Tamer Mohamed.

Gun model: ["Low Poly Portal Gun"](https://sketchfab.com/3d-models/low-poly-portal-gun-23ce7b9596014d4eb4557ce88fc8ae3a) by [Pete_YT](https://sketchfab.com/Pete_YT), licensed under [CC BY 4.0](http://creativecommons.org/licenses/by/4.0/).
