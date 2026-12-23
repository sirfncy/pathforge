# Pathforge

A mazing tower defence with a factory behind it. Mine, chop and smelt, let belts carry the ammo to your
towers, and wind the monsters' road into a maze.

[![Pathforge](site/img/card.jpg)](https://sirfncy.github.io/pathforge/)

**[Download for Mac and Windows](https://sirfncy.github.io/pathforge/)** – an early build. It updates itself.

## From source

Pathforge is made with [Godot 4.7](https://godotengine.org), in GDScript, and every model is built by its own
code. Open the folder in Godot and press Play, or:

```sh
godot --path .             # play
godot --path . -- --maze   # a finished maze in the middle of a fight
sh tests/run.sh            # test the rules
sh tests/balance.sh        # three kinds of player through 60 waves
```

`sim/` holds the rules, `view/` draws them, `game/` is the game round them and `shell/` the app that fetches
new versions. How and why it all works: [docs/DESIGN.md](docs/DESIGN.md).

## Credits

Created by Emil Seres. Sounds and mouse pointer by Kenney, music by RandomMind (all CC0).
