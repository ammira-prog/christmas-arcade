# Christmas Arcade

Three cozy Christmas mini-games in one Godot project (Godot 4.x, GDScript, GL Compatibility renderer).

1. **Operation: Slippery Penguin** - endless skating, lives, power-ups, high score.
2. **Christmas Jigsaw** - 100 interlocking pieces (10 x 10), drag and snap.
3. **The Christmas Hunt** - 24 hidden objects in one picture, checklist, hints, zoom.

## Open it
Godot Project Manager -> Import -> pick `project.godot` -> open. The first open imports the art and sound (takes a moment). Press F5 to play.

## Folders
- `scenes/` - one scene per screen (menu + 3 games)
- `scripts/autoload/` - SaveManager, AudioManager, Game (scene switching)
- `scripts/ui/` - shared pieces: buttons, snow, confetti, pop-up cards
- `scripts/penguin|jigsaw|hunt|menu/` - each game's own code
- `data/hunt_data.gd` - the 24 hidden objects and where they are in the picture
- `assets/` - pictures, music, sounds, font

## Swap the artwork
- Jigsaw picture: replace `assets/jigsaw/christmas_party.png` (any 3:4 picture works).
- Hunt picture: replace `assets/hunt/scene.png`, then edit the `[x, y, radius]` numbers in `data/hunt_data.gd`.
- Penguin sprites: `assets/penguin/*.png` (keep the file names).

## Android
Needs Godot export templates, the Android SDK and a JDK (Editor -> Editor Settings -> Export -> Android). The project is already set to portrait and uses the Compatibility renderer.

Font: Poppins Bold (SIL Open Font License).
