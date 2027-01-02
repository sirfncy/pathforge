# TD-Factory

## Concept
A TD game (Element TD / Warcraft 3) combined with Factorio-like automation using belts.
Mac first. Single player now, multiplayer later.

## Engine and style
- Godot 4, GDScript, 3D.
- Camera: orthographic, about 45° rotation and 55–60° tilt. No perspective.
- Models: built and sculpted by our own code, no imported ones (see "How it looks").
- Glow: WorldEnvironment with glow, particles for effects.

## Game design
- The map is a grid. Towers, belts and fences are placed on the grid, anywhere.
- Resources are gathered from the planet's nodes with mines. Mines feed belts.
- Resources (wood, stone, minerals) are turned into ammo in factories via recipes. One recipe per building.
- Fences never block completely. They lengthen the path. Monsters do not break through.
- Monsters come in waves. 15 per round, 10 rounds. Each wave has new monster types with more HP.
- A round is won when all monsters are dead, or when they have leaked through and the player has lives left.
- Loss when the number of leaked monsters reaches the limit.
- The game should be hard.

## Architecture (important)
- The simulation (waves, pathing, economy, belts, recipes, damage) is separate from the view.
- The simulation runs at a fixed tick rate, not on the _process delta.
- The view reads the simulation's state and draws it.
- The reason: multiplayer later becomes easier.

## Way of working
- Take small steps. Test each step before the next.
- Git commit after every working milestone.
- Ask before larger design decisions.

## Code structure
- `sim/` – pure simulation. `RefCounted` classes, no nodes, no rendering, no `delta`.
  Integer coordinates on the grid. Everything that changes the game state goes through the simulation.
- `view/` – nodes that read `SimWorld` and draw. Must never change the simulation's state directly.
- `game/` – the glue: `main.gd` owns `SimWorld`, drives it at a fixed tick and sends the player's commands in.
  `dev_scenes.gd` has the ready-made bases and fights for looking and measuring (`--maze`, `--battle` …).
- `game/ui/` – `hud.gd` is the screen as a whole, `building_panel.gd` the selected building's panel; both are
  put together from the pieces in `ui.gd`, in the plates of `ui_theme.gd`.
- `shell/` – what players download: it holds the game as a pack and starts it, or a newer one (see "Versions").
- `tests/` – headless tests of the simulation: `./tests/run.sh` (also fails on script errors).

## Decisions
- **Pathing (2026-11-26):** open map with a fixed entrance and exit. One shared flow field
  from the exit, 8 directions: straight steps cost 10, diagonal 14. Diagonals may not
  cut corners, so monsters cannot slip between two fences placed diagonally to each other. A fence may only be placed if the entrance and all monsters on the map
  can still reach the exit. Monster positions are fixed-point integers (1000 units per tile).
- **Towers (2026-11-26):** towers block the path just like fences and follow the same rule (the path may
  never be closed). Shots are projectiles in the simulation that home in on their target and disappear if the target
  dies. Towers aim at the monster with the shortest remaining path to the exit. Distances are computed with an exact
  integer square root (`SimWorld.isqrt`).
- **Waves (2026-11-26):** waves arrive on a timer regardless of what the player does (30 s build time, then a new
  wave every 35 seconds, so they can overlap). The player has 20 lives for the whole game; a leaked monster
  costs one life. Victory when all 10 waves are done with lives left. Monster types differ in HP, speed
  and size/shape. Wave data lives in `sim/sim_waves.gd`, the looks in `view/monster_view.gd`.
- **Economy, step 1 (2026-11-26):** one resource, minerals. The chain is node -> mine -> belt -> factory
  -> belt -> tower. Mines may only stand on nodes and nothing else may be built on nodes. The factory has
  one recipe (1 mineral -> 3 ammo) and stores its input and output. Towers fire one projectile per ammo
  and do not fire without it. All buildings block the monsters' path. Belts carry one item per tile.
- **Build cost (2026-11-26):** towers cost minerals (10). Mines, belts, factories and fences
  are free. The player's funds are the minerals in the factories' storage, so towers and ammo compete for
  the same minerals. No starting capital and no refunds when demolishing.
- **Recipes and tower types (2026-11-26):** the second resource is metal (its own nodes). The products are
  ammo for different tower types: rifle towers take ammo (1 mineral -> 3 ammo), cannon towers take shells
  (1 mineral + 1 metal -> 2 shells) and deal area damage. The recipe is changed by clicking the
  factory; inputs stay, finished products of the old kind disappear. Cannon towers cost
  15 minerals + 10 metal. Recipes in `sim/sim_recipes.gd`, tower types in `sim/sim_tower_types.gd`.
- **Graphics (2026-11-26):** Warcraft 3-inspired, fantasy with goblin tech. Painted terrain in a shader,
  warm light, forest around the map, grid only while building. The bought-in models of the first weeks
  have all been replaced by our own (see "How it looks").
- **UI and sound (2026-11-26):** WC3-inspired UI in `game/ui/` (resource bar,
  command panel with build menu, info panel where the factory shows in -> out like Satisfactory).
  Sound effects from Kenney's RPG Audio, Impact Sounds and Interface Sounds (CC0) in
  `assets/audio/sfx`; music by RandomMind on OpenGameArt (CC0) in `assets/audio/music`.
- **Ammo on belts (2026-11-26):** towers never pass ammo on. Ammo queues on the belt in front of
  the tower and is taken in as the tower fires (the belt stands still when the tower's magazine is full).
  So every tower needs its own feed. The tower's own magazine holds 10 shots and is refilled
  automatically from the belt.
- **Map, terrain and pacing (2026-11-27):** the map is 40×60 – monsters still run 40 tiles
  along x, the map is twice as wide across. Natural terrain (rock ridges, boulders, lakes) is
  generated from a fixed seed in `sim/sim_terrain.gd`; it blocks monsters like fences, can't be
  built on or removed, and every feature is only kept if the path stays open. The first wave
  comes after 3 minutes, or 5 seconds after the player has built 10 fences, 20 belts or loaded
  a tower ("5, 4, 3, 2, 1 – They are coming!"). New games open with an intro panel.
- **Title screen, saving (2026-11-27):** the game starts on a title screen (Play / Continue / Quit)
  with the logo and a poster made of the game's own pieces (`tools/pictures.sh`, which also takes the web page's pictures). Games are saved
  with `sim/sim_save.gd` (menu, F5/F9); a loaded game continues exactly like the original.
- **Look (2026-11-27):** Avenir Next for text and DIN Condensed for headings and numbers. Defeat
  floods the screen red before the end panel. Balance on the new map: strong bot wins with 8
  lives left, medium loses around wave 8–10, weak in wave 4.
- **Wood, stone, storehouses, upgrades and relics (2026-11-27):** this replaces the earlier
  mineral/metal economy and tower costs above.
  - Three resources, each from its own nodes: **wood** and **stone** (several nodes spread over the
    map) and **minerals** (a single 2×2 node at the map's edge, kept for upgrades).
  - Towers, mines, belts, factories, fences and storehouses are all **free** to build. What limits
    the player is logistics: every tower needs its own ammo feed.
  - Ammo comes from factories: wood → 4 arrows (Arrow Tower), stone → 2 boulders (Splash Tower,
    which hurls a big stone and damages everything around the impact).
  - The **storehouse** is the bank: belts deliver wood, stone and minerals into it (500 capacity).
    Upgrades are paid from what the storehouses hold.
  - **Upgrades** cost minerals and branch two ways, keeping the base tower's ammo, kills and level:
    Arrow Tower → Sniper Spire (long range, heavy bolt) or Volley Tower (very fast, light hits);
    Splash Tower → Trebuchet (huge range, slow, devastating) or Rockfall Tower (short range, wide
    impact). Defined in `sim/sim_tower_types.gd`.
  - Each tower counts its **kills** (shown when the tower is selected).
  - **Levels (replaces relics, which were removed again):** towers level up from kills – level 2
    at 10 kills, 3 at 30, 4 at 60, 5 at 100 (5·L·(L−1)). Every level adds +1 DPS, spread exactly
    over the shots in integer math. The tower panel shows base values with the bonus in
    parentheses, e.g. "DPS 37.5 (+2) · Damage 25 (+1.3)", plus a Demolish button.
  - **UI:** Build (B) opens a window in the middle of the screen with every building grouped in
    categories (Logistics, Defense) in a scrollable list. A hotkey bar at the bottom centre holds
    1 Belt, 2 Mine, 3 Factory, 4 Arrow Tower, 5 Splash Tower, 6 Splitter.
  - Balance (bot assumes ~1.5 towers per mine and 60/40 wood/stone mines): strong wins with all
    20 lives, medium loses in wave 10, weak in wave 6.
- **Splitter (2026-11-27):** like Satisfactory's. Takes items only from the belt behind it and
  hands them out in turn to front, left and right; a missing or full output is skipped. Built
  directly on a belt (it takes the belt's place, direction and item) or where a belt ends (it
  follows that belt's direction). It can feed belts, factories, towers and storehouses.
  `sim/sim_splitter.gd`.
- **Performance (2026-11-27):** static scenery (forest, bushes, terrain rocks) is drawn as
  MultiMeshes (`view/static_batch.gd`). Graphics setting Low / Medium / High (default Medium)
  controls shadows, MSAA, SSAO and a 3D render scale with FSR on high-DPI screens. Profile with
  `godot --path . -- --battle --profile [--quality=low|medium|high]`.
- **Town Hall and tiers (2026-11-27):** the Town Hall is free but there can only be one. It
  raises the settlement's tier (kept by the world, so rebuilding the hall does not lose it).
  Tier 2 costs 150 wood + 150 stone from the storehouses and unlocks mines on the mineral node
  and tower upgrades (before that the upgrade buttons are greyed out). Tier 2 is the maximum for
  now. `sim/sim_town_hall.gd`. An FPS counter sits in the top left.
- **Towers, harvesters, build time, UI pass (2026-11-27):**
  - One **Tower** is built and then given a role for free: Arrow Tower or Splash Tower (tier 1);
    their upgrades still need tier 2. A plain tower does not fire.
  - **Harvester** = a mine for wood nodes; mines now work only on stone and minerals.
  - Buildings take time to build (belt 0.5 s, splitter 1 s, Town Hall 6 s, others 3 s) and do
    nothing until done; the view shows dark scaffolding with the building rising inside.
  - Waves vary from 5 to 20 monsters with total HP kept on the old curve. Balance unchanged:
    strong wins with 20 lives, medium loses in wave 10, weak in wave 6.
  - Hotkeys: 1 Mine, 2 Belt, 3 Splitter, 4 Factory, 5 Tower. Top bar: next wave centred,
    resources and menu at the right; lives and kills bottom left; no pause and no speed buttons
    (the player cannot pause: time goes on behind the menu too); sound on/off in Settings. HP bars show fresh damage in yellow for a
    second before it drains away. Overlay text is white.
  - Graphics: the 3D render resolution is capped by pixel count per quality level (FSR
    upscaling), which keeps 5K windows fast. Icons are rendered with the game's muted light.
- **Straight paths, 15 waves, 10 lives, look (2026-11-27):** monsters walk whole tiles in 4
  directions (no diagonals). 15 waves (fast late waves were slowed after balancing), 10 lives.
  Balance bot: strong loses in the final wave 15, medium in wave 9, weak in wave 4. Warm sun
  against a cool fill light, more saturation; the forest outside the map fades into the dark. Medium quality renders 3D at ~1080p internally.
- **Logistics fixes (2026-11-27):** factories hand products to any neighbour that takes them
  (front first), so a belt on any side works; belts pointing into a factory never get its
  products. Splitters take items from any side and hand them to the other three (so one dropped
  on a curve keeps the line moving). A belt placed in a hole between a feeding belt and a
  receiving belt turns to join them, regardless of the selected rotation. The factory panel
  shows input/output per minute, productivity and status, Satisfactory-style.
- **Hotbar categories, Town Hall 2×2, walls (2026-11-27):** the hotkey bar holds the categories
  Town, Logistics (belt, splitter, storehouse), Production (mine, harvester, factory) and Defense
  (tower, wall) on keys 1–4; picking one opens a row of its buildings above the bar. The Town
  Hall covers 2×2 tiles (a walled keep with corner towers). Fences look like stone walls with a
  tower at each end of a wall line and pillars at corners.
- **Armory, Academy, separate towers (2026-11-27):** factories have exactly one input (back)
  and one output (front). Arrow Tower and Splash Tower are separate buildings again. Number
  keys pick the n-th building of the open hotbar category; categories have no key.
  **Armory** (Production, 2 tiles wide, two back inputs, one output): minerals + 2 wood →
  4 fire arrows, minerals + 2 stone → 2 heavy boulders. Towers hold up to 10 special shots
  besides their normal ammo, fire them first, and they deal 170 % damage.
  **War Academy** (Special): global research for all towers – damage +10 %/level, attack
  speed +8 %/level, range +0.3 tiles/level, 5 levels each (the first two go on since 0.8.0), costing wood, stone and minerals.
  Early waves have less HP; fresh damage on HP bars fades after 0.35 s.
- **Costs, miner levels, 20 waves (2026-11-27):** walls cost 1 stone (2 from 2026-11-30, no wall limit), towers 3 stone + 1 wood
  (from storehouses). Mines and harvesters store 20 and can be upgraded to level 2 (40 stone /
  40 wood) for 60 instead of 40 per minute. 20 waves; waves 10 and 20 are single bosses
  (Warlord, Overlord) that cost 5 and 10 lives if they get through. Bigger splash radii.
  Hotkeys 1–4 open the categories (Production, Logistics, Defense, Special). New belts only
  join a line's start if nothing feeds it, so parallel lines can be laid side by side.
- **Feedback pass (2026-11-27):** monsters bleed (a fading blood pool) and burn away when they die; while building, the monsters' path shows as faint red arrows; demolishing refunds
  the full cost (incl. upgrades) into the storehouses; belt panels show flow per minute and
  time standing still, mines their idle time; towers out of ammo get a pulsing "!" and, when off
  screen, a red marker at the screen edge. The game's only accent colour is red (the main button, what is picked, warnings).
- **Slower belts, open map (2026-11-27):** belts move about one tile per second. The Armory
  needs Town Hall tier 2. Terrain has short rock clusters (a few longer ridges) and two streams
  that run from lakes out of the map and on into the forest. Walls and splash towers are brown
  brick; towers without ammo are greyed out; dragged belts join neighbouring lines at both ends.
- **Start rule (2026-11-27):** no build timer in a real game – the first wave is called 30 s
  after three towers stand. Ammo is slower to make (arrows 1 s, boulders ~1.8 s per batch).

### Mineral-priced extractors (round N+1)
- Mine and Harvester cost 1 mineral each. The player starts with 2 minerals in a world-level
  reserve (not in a storehouse); it is spent before storehouse stock, and refunded minerals that
  do not fit in a storehouse go back to it.
- The start text "Build N more towers" is gone; the first wave still comes 30 s after 3 towers.
- Hotbar slots always show their name in small text; the storehouse shows blue intake arrows on
  all four sides (no output). Wood nodes stand on brown forest soil drawn by the terrain shader.

### Belt bridges (Town Hall tier 2)
- A Belt Bridge is a raised belt built on top of a ground belt (SimWorld.bridges, its own
  layer). It passes items to a bridge in front, or down onto whatever is in front.
- A ground belt whose front has a bridge pointing the same way feeds up onto it (drawn as a
  ramp up); a ground belt right after a bridge running the same way is drawn as a ramp down.
  A belt under a bridge never feeds up, so the two lines cross without mixing.
- Demolishing a tile with a bridge removes only the bridge. Cost: 1 wood + 1 stone.
- Bridges and splitters run at the pace of the belt that feeds them, so a Mk3 line stays one.

### Even production numbers
- Miner and Harvester: 90 per minute (level 2: 120). A belt carries about 60 a minute, so a
  full miner needs two belts out.
- Factory: arrows 1 wood -> 2 arrows every 2 s (30 wood -> 60 arrows a minute); boulders
  2 stone -> 1 boulder every 4 s (30 stone -> 15 boulders a minute).
- Splash tower: a volley of 3 boulders (one ammo each, landing a little apart) every 4 s.
- Factories and armories start without a recipe and take nothing until one is chosen.

### War Academy store
- The academy has two intakes at the back (one per tile) and its own store. Research is paid only from that store, so resources must be
  belted in first. Demolishing it returns the store to the storehouses. Save v11.
- Selecting a large building rings its whole footprint.

### Storehouse output, unlocks, panels
- The storehouse is directional: back and sides are inputs, the front is an output that hands
  stored items out one kind after the other (save v12).
- Extractor level 2 needs Town Hall tier 2 (button hidden before).
- Buildings with "tier": 2 in the catalog (Armory, Belt Bridge) are hidden until that tier;
  when unlocked during a game they get a NEW tag until first picked.
- Miner and tower panels follow the factory layout: node/ammo card, work column, output card.
  The tower's input card shows the ammo it uses per minute when firing non-stop.
- All port arrows share one size (the storehouse's); blue = in, orange = out.
- Demolished buildings tip, sink and vanish in dust.

### Ammo per minute
- Towers pay ammo per attack in units: an item is worth 6, an attack costs the type's
  shot_cost (default 6). Arrow tower: shot_cost 4 → 60 arrows for its 90 shots a minute.
  Splash tower: one boulder per 3-boulder volley, every 4 s → 15 boulders a minute.
- Demolish: a short shudder, the building sinks into the ground, debris and a dust ring.

### Town Hall store, top bar, weapon animation
- The Town Hall takes deliveries on every side into its own store (200 each); tier upgrades
  are paid only from it (save v13).
- The top-right bar shows lives, kills and the menu; there is no global resource count.
- Tower upgrades are hidden until tier 2; the stats line is gone. Tower level shows as small
  gold diamonds at the tower's foot.
- Factories without a recipe get the same pulsing "!" as towers without ammo.
- Shots leave from the weapon and fly in an arc (boulders high, arrows flat). A catapult shows
  a boulder in its bucket while loaded, a ballista its bolt; both jerk when they fire.
- Balance: Crawlers 45 hp ×9, Shells 240 hp ×8, Beasts 850 hp; splash boulder damage 32.

### Research tree, slower towers
- War Academy works like the MAM: pick the next node of a branch (damage / speed / range,
  five levels each, from a root node). The academy then takes only what that node costs and
  completes it by itself once everything is delivered. Nothing is taken without a target.
  Two of the branches go on after the fifth level: see "Bosses with tricks, research that goes on".
- The Town Hall takes only what the next tier needs, up to the amount; nothing at the top
  tier. Reaching tier 2 gives 1 mineral (for a mineral miner).
- Towers: arrow 1 shot/s, 37 damage, 30 arrows a minute; splash a 3-boulder volley every 5 s,
  40 damage each, 15 boulders a minute. Ammo credit: an item is worth 12 units. Special ammo
  uses the same credit. Each tower level adds 15 % damage.
- Armory: fire arrows 1 mineral + 1 wood -> 2 every 2 s; heavy boulders 1 mineral + 2 stone
  -> 2 every 4 s. Storehouse holds 100 of each. 45 s between waves.
- A bridge placed on a belt runs across it; a belt led into a bridge from the side turns it.

### Quests
- A real game is led by quests (SimWorld.quests). Quest 1: build an arrow and a splash tower;
  when both stand the first wave comes 30 s later. Quest 2: upgrade the Town Hall to tier 2;
  the hall only takes deliveries once the monsters have arrived. The quest panel sits under
  the lives in the top right. "Start waves" and the tower-count start rule are gone.
- At most 30 walls may stand at once (only said when the player hits it). Save v14.
- Game time under the FPS; the menu button has a drawn, centred icon.

### Quest 1 = two towers, nodes block monsters
- Quest 1 is any two finished towers (the panel shows just the steps, no titles or hints).
- Resource nodes are not walkable: monsters go around them.
- Splash tower: one 120-damage boulder every 5 s (same DPS as the old volley).
- 60 s between waves; non-boss waves have about 25 % more monsters; wave 5 Beasts 650 hp.
- A belt line drawn from a source (factory output, belt, mine) is never reversed or re-joined
  on release, even when it ends at a splitter.

### Quest line v3, late waves, dusty path belts
- Quests: 1) 3 finished towers – calls the first wave, 60 s later; 2) build the Town Hall;
  3) deliver and upgrade it to tier 2; 4) build a Miner on the mineral node.
- Walls are capped at 40 only until the first quest calls the monsters; then no limit.
- Waves 6 and later have half their former HP.
- The mineral node moved in from the map edge (0.55, 0.1).
- Belts under the monsters' path get dirt-coloured rails, so no dark rail arcs show
  through the gravel strip on curves.

### Tier 3, Factory, Sniper Tower, magic ammo
- The Town Hall can only be built once quest 1 is done (greyed out before).
- Renamed: Factory → Ammo Factory, Armory → Ammo Factory Plus (later Arcane Ammo Factory); fire arrows / heavy
  boulders → Magic Arrows / Magic Boulders (cyan-violet, strong glow, also in flight).
  Magic ammo now hits 2.5× (was 1.7×).
- New Factory (tier 2, two tiles like the advanced one): wood + stone → Timber Frames.
- Town Hall tier 3 costs 200 minerals + 200 timber frames and unlocks the Sniper Tower
  (built directly; arrow ammo, range 7.5, 150 damage every 2.5 s). The old Sniper Spire
  upgrade is gone; the arrow tower keeps the Volley upgrade.
- Waves: 90 s apart, about 20 % fewer monsters, waves 6+ at 55 % of their previous HP.
- The wave label reads "Wave 11: Behemoths in 22 s".
- Dragging a belt line across another belt hops over it on a belt bridge (tier 2): an
  existing bridge turns to carry the line, otherwise one is built.

## Waves on demand, tower items, tiers 4–5, water

- **Starting waves:** a "Start wave" button at the top sends the next wave now. It only shows
  between waves: while a wave runs, the bar names it and counts the monsters left. (The sim
  still supports auto waves for tests; the game has no toggle.) The sim keeps the tick each wave started (`wave_starts`) and counts the waves
  beaten in a row (`waves_cleared`: every monster spawned, none left alive).
- **Tier gates:** in a quest game a tier also needs a beaten wave: tier 2 needs wave 3, tier 3
  wave 7, tier 4 wave 11 and tier 5 wave 15. Tier 3 costs 200 minerals. Tier 4 costs 300 each
  of minerals, wood and stone; tier 5 costs 150 aether and 400 minerals. Tier 5 is the last.
- **Tower items** (`SimItems`) never travel on belts. The **Item Forger** (it replaces the Factory and
  timber frames) slowly forges one item from a large pile of resources (2–3 min each). The item
  waits in the factory until the player takes it. Every third wave, one monster carries an item and
  drops it when it dies. An item can go on a tower (one per tower; a second one swaps places) or
  down on open ground. Taking it off removes its effect. Items:
  Stone of Wisdom (+3 levels), Windrunner Charm (+75 % attack speed), Hydra Fang (3 targets),
  Titan's Heart (+100 % damage), Eagle Eye (+60 % range), Assassin's Mark (30 % of shots deal 4×),
  Ricochet Stone (3 bounces at 75 %), Storm Shiv (electric shots; every 3rd attack sends chain
  lightning through 6 monsters). A tower with an item has a floating charm of its colour and shape,
  and a ring of light at its foot.
- **Slow Tower** (tier 2): fed minerals straight from a belt. It does no damage; its pulse slows
  every monster in range by 45 % for 2 s.
- **Storm Tower** (tier 5): fed aether. Chain lightning through 5 monsters.
- The **Sniper Tower** takes magic and aether arrows like the Arrow Tower. Towers hold 5 ammo.
- **Aether** (tier 4): a second special node. Aether arrows and boulders deal 4.5× damage. Aether also
  goes into the Assassin's Mark (tier 4) and the Storm Shiv (tier 5).
- **Water** (tier 4): a Water Pump stands next to water and fills the pipes joined to it. Any building
  next to a pipe or pump with water works 50 % faster (miners, harvesters, all factories).
  Monsters walk over pipes.
- **Quests:** 14 in a row: towers, Town Hall, tier 2, mineral miner, Slow Tower, Item Forger,
  equip an item, tier 3, Sniper Tower, tier 4, aether miner, Water Pump, tier 5, Storm Tower.
- The info panel no longer shows a description under a building's name.

## 30 waves, Item Forger, Diablo-like look

- **30 waves.** Every 10th wave (10, 20, 30) is a boss: one huge monster that costs 5 lives if
  it gets through. Waves 1–2, 4, 7 and 9 were made tougher.
- **Item Forger** (was Item Factory). Recipes use two resources (two inputs). Tier 2 has Stone of
  Wisdom, Windrunner Charm and Titan's Heart; Eagle Eye and Hydra Fang come at tier 3, Ricochet
  Stone and Assassin's Mark at tier 4, Storm Shiv at tier 5. Only unlocked recipes are shown.
  Once forging starts, the forger takes no more resources. The finished item goes straight to the
  inventory; if it is full, it waits and nothing new starts. Monsters drop items only after the
  first Town Hall upgrade.
- **Look:** earthy, desaturated grading with cool shadows and warm highlights, a heavy vignette,
  beveled bronze-rimmed buttons and bronze-trimmed panels. Minerals are crystal clusters; the
  Slow Tower pulses a frost wave; the Volley Tower is a square keep with a bronze turret.
- The map is 38 × 56. Resources in store show in the top bar.

## Two upgrades for every tower

- Arrow: Volley (fast) or Ranger (longbows: far, heavy). Splash: Trebuchet or Rockfall.
  Sniper (tier 4): Deadeye (map-wide, huge damage) or Bombard (explosive shells).
  Slow (tier 3): Frost Spire (65 % slow, wider) or Tremor (pulse slows a little and hurts).
  Storm (tier 5): Tempest (lightning through 9) or Thunder Spire (3 monsters, huge hits).
- The plain "Tower" type is gone. The Sniper is a hooded marksman with a long rifle on top of
  its tower (bullets); Rockfall is a rock outcrop with a siege catapult.
- Hovering an upgrade shows every stat that changes, old -> new.

## Tower roles and a bigger Item Forger

- The **Item Forger** covers 2×2 tiles: its cell, the tile to its right and the two in front.
  The two intakes stay at the back of the back row.
- Towers now differ by more than numbers. New optional type fields: `hits` (monsters per
  attack), `aim` (`"strongest"` = most hit points first) and `min_range` (a blind spot).
  - Volley: 2 targets, very fast, short range, eats arrows. Ranger: long range, steady.
  - Sniper, Deadeye and Thunder Spire aim at the toughest monster in range.
  - Trebuchet (2.5 tiles) and Bombard (2 tiles) cannot hit monsters close to them.
  - Rockfall: rapid, wide boulders at short range. Tempest: faster, lighter bolts than Storm.
- Each tower family has its own stone colour (marble Deadeye, sooty Bombard, blue-grey Slow,
  violet Storm, slate Tempest) so look-alike round towers are told apart.
- Dev: `--demo-maze --tower-lineup` lines up every tower type for a close look.

## New game: map seed and difficulty

- Play opens a "New game" panel: a map seed (random by default, can be typed or rolled again;
  text is hashed) and a difficulty. Normal, Hard and Brutal give the monsters +0 / +20 / +40 %
  hit points (`SimWorld.difficulty`, saved with the game). The map itself is saved as cells.

## Big update (2026-12-01)

- **Fog of war** in real games: only the path and its nearest wood/stone node start out seen;
  every building (not belts or pipes) lights up a radius of 5. Unseen tiles can't be built on.
- **Look:** bright, warm goblin style; a light sandy road with a dark rim.
- **Factories are 2×2** (Ammo Factory, Plus, Item Forger, Academy, Smelter): two intakes behind
  the back row, output in front of the front row. Moving gears, hammers, chopping axe, big drill.
- **Iron** (tier 3 mining) and the **Smelter** (tier 3): iron bars (2 iron + 1 wood, 10 s) and
  steel (3 iron + 2 stone, 16 s). Bars and steel feed Town Hall tiers 4–5, the Item Forger and
  Belt Mk3. **Belt tiers:** Mk1 wood (free), Mk2 stone (×1.5, tier 2), Mk3 iron (×2, tier 3); lay a faster
  belt over a slower one to upgrade it.
- **Aura Tower** (tier 5): no attack; +25 % damage, +25 % attack speed or +15 % range to towers
  in range (stacks).
- Towers are no stores (one round at a time; since 0.8.3 up to four, see below). Splitters feed only belts that start at them.
  Monsters smash ground belts they walk over (bridges are safe). Resource nodes move with the seed.
- Victory screen with statistics; seed shown in the top-left corner; New Game card with a map
  preview, seed dice and a ‹ difficulty › selector.

## Endless, priorities, water (2026-12-01)

- **Endless:** real games never run out of waves; the game ends only in defeat. How the waves past
  30 grow: "Balance and mazes".
- **Priority:** each tower can aim at the monster furthest along the road (default), the one
  with most health or with the lowest, the one nearest to it, or healers first – icon buttons in the tower panel.
- **Water:** besides +50 % speed, the finest items (Assassin's Mark, Storm Shiv) can only be
  forged by an Item Forger next to a pipe with water.
- Cheats in the chat box (Enter): givemeeverything, greedisgood, killall, unlocktier2–5.

## Ammo rates, aether bolts, Splitshot, weather (2026-12-01)

- Towers' ammo use per minute: Volley/Ranger 45 arrows, Cannon/Trebuchet 30 boulders, Sniper
  45 and Deadeye/Splitshot 60 magic arrows, Frost/Tremor 30 minerals, Tempest/Thunder 40
  aether bolts. (Newer numbers: "Balance and mazes".)
- Arcane Ammo Factory: magic arrows, magic boulders, and (tier 4) aether bolts – the only ammo of
  the Storm family. Storm upgrades cost aether.
- Smelter (3×2): iron bars (15 iron), steel (15 iron + 10 stone), aether glass (10 aether).
  Items made with them are extra strong (Eagle Eye, Ricochet Stone, Storm Shiv).
- Splitshot (was Bombard): three arrows at three monsters. Water pump: house on the shore, wheel
  in the water, one pipe outlet. One War Academy only. Miners make 120 a minute; belts carry
  60 / 90 / 120.
- Look: idle buildings stand still; grass tufts round buildings; short nights and rain now and
  then (view only).

## Monster traits (2026-12-22)

- Waves can have traits, each beaten by a tower trait: Armored (half damage) – Pierce, Stealth
  (can't be aimed at) – Detect, Regen (heals) – Burn, Immune (no slow or stun) – Arcane. The data
  is in `sim_traits.gd`, `sim_waves.gd` and `sim_tower_types.gd`; a test checks that every counter
  is unlocked before the first wave that needs it.
- The first Stealth wave (8) is smaller than the starting lives: missing Detect is a lesson, not
  the end. Wave 13 is the real exam.
- Regen is 2 % a second, 0.5 % for bosses. Detect towers only reveal while supplied with ammo.
- Splits and Healers came later: see "Early starts, hungry towers, two kinds of monster and a second rift".
  So did the tricks of the bosses: see "Bosses with tricks, research that goes on".

## How it looks (2026-12-22)

Everything you see is made by code in this repository, out of round and worn shapes: old wood, stone,
iron and bronze. The world is muted; what glows is what matters in the fight. The interface is dark
oak and bronze with grey text, and red is its only accent.

- **Light** – `view/lighting.gd` has all of it in one place: the sun over the day, the moon, the sky and
  the mist. `view/lamps.gd` lets fires, windows and crystals light the ground at night (a small map that
  the shaders read, so it costs nothing per lamp). Rain and golden evenings come from `game/weather.gd`.
- **Land** – one shader, `ground.gdshader`: grass, trodden sand, gravel, leaves and lakes from two small
  masks that `GridView` paints from the grid, and `assets/land.png` for what one sees close by
  (`tools/land.gd` paints it). The waves on the lakes are `assets/water.png` (`tools/water.gd`): their
  slopes, and the net of light they throw on the bottom. Trees and bushes are balls with tufts of leaves
  (`view/foliage.gd`), rocks, ore, reeds and water lilies are in `view/models.gd`. Crows, butterflies and
  fireflies: `view/wildlife.gd`.
- **Walls** – `view/stonework.gd`: dry stone, two courses of fitted blocks and a flat stone on top, with
  a pier where the wall turns or ends. They must read at once as something one cannot walk through.
- **Rift** – where the monsters come from: `view/rift.gd`, its stones in `view/buildings.gd`. The next ones
  are seen climbing up out of it before they count (`MonsterView`); before a boss the fire rises in it and
  the ground trembles. The simulation knows nothing of this.
- **Village** – what you defend, in `view/village.gd`. It shows the lives: ten of them are five houses that
  first burn and then lie in ashes, and the chapel burns with the last one. A monster that gets through
  runs on and strikes the next house (`MonsterView`), a boss goes from house to house, and a life won back
  brings carpenters. When all is lost the camera goes there, and the end screen waits for the last blow.
  `--lives=4` starts the game with so many.
- **Monsters** – ten creatures of hide, bone, stone and embers, sculpted by `tools/beasts` (`bodies.gd`
  describes them, `bake.gd` bakes them into `assets/monsters`). One mesh each; `beast.gdshaderinc` moves
  the joints. Later rounds show older, darker ones.
- **Towers** – `view/towers.gd` builds them, `view/tower_rig.gd` moves their weapons: they load while they
  reload, are ready just before the shot, and jerk when it leaves. Shots, trails, smoke, sparks and
  lightning are drawn by `view/fx.gd` in two draw calls.
- **Buildings and belts** – `view/buildings.gd` and `view/belt_shapes.gd`, made with the parts in
  `view/kit.gd`; what moves on them is in `view/machinery.gd`. Goods must always be seen to go somewhere:
  a raised belt ends in a chute with a hatch, a splitter has a slide down into its lid, a wall lets a
  belt through under a stone arch, and belts on the monsters' path are trodden full of sand.
- **Items** – `view/charms.gd`: twelve things that say what they do by their shape.
- **Interface** – `game/ui/ui_theme.gd`. The plates are baked by `tools/ui_art.gd`, the symbols by
  `tools/glyphs.gd`, the logo and the app's icon by `tools/logo.gd` (all three with real light on metal).

### Speed

- `view/mesh_bake.gd` joins the parts of a building into one mesh with the colours in its corners, and
  `StaticBatch` draws forest and rocks as instances per patch. The detail of a mesh follows the
  resolution that is really drawn (`GameSettings`).
- Judge looks and speed in a maze: `godot --path . -- --maze` (walls and towers in a real maze with wave 9
  in it; add `--quality=high`, `--look=x,y,zoom`, `--profile`). At 3200×1800 on an M2 Pro: 80 FPS at High,
  120 (what the screen can show) at Medium and Low.
- The path search is a plain queue instead of a heap: the same answer 15 times faster, as every step
  costs the same. Holding a wall over the map used to cost 10 ms in every frame.
- What you build in a pause is there at once: `SimWorld.apply_commands()` carries it out without
  a tick, and the game goes on exactly as if it had come with the next one (there is a test).
- `GridView.sync()` looks only at the tiles that changed and rebuilds a model only if its look did
  (`_look_of()`); the ground, the mist and the fences follow the same way. The slowest frames while
  you build went from 28 ms to 17.
- Rocks (`MeshBake.with_coarser()`) and monsters (`lod_bias`) are drawn with fewer triangles where they
  are small in the picture. Trees are not: their shadows get thinner, and that shows.
- A third of the towers look for a target in each tick, in the view only; the others keep theirs.
- Symbols in the interface are pictures (`GlyphIcon`), never characters such as ▲ or ★: the fonts lack
  them, and to look for a font that has them took up to 76 ms the first time.

### Tests and pictures without a window

- `tools/unseen.py` runs Godot with its graphics but without a window, a Dock icon or sound:
  `tools/unseen.py --path . --resolution 1600x900 -- --maze --shot=/tmp/maze.png`.
- `tools/pictures.sh` makes the poster and the web page's pictures anew. They are staged with the game's
  own rules (`tools/staged.gd`; `poster.gd`, `labyrinth.gd` and `pictures.gd` lay them out): every tower is
  fed by a real belt, and a tower without ammunition is reported.

## Balance and mazes (2026-12-23)

The road is what the player builds, so a wave is measured by it: **how much of the road does its best
monster walk before it falls?** `sh tests/balance.sh` plays three kinds of player through 60 waves in about a
minute and prints just that (`--difficulty=1` for Hard, `--difficulty=2` for Brutal). What a player builds, how
fast the maze grows and how often the towers have ammo are guesses at the top of `tests/balance.gd`: look at the
curve, not at single numbers.

- **The goal:** the waves get steadily closer to the village. A casual player's first game ends in the teens, one
  who keeps building a maze and new towers sees the end of the forties, and nobody holds for ever. Before, everybody did:
  from wave 20 the monsters were dead after a tenth of the road.
- **Waves 1–8 have their own section below.** From wave 9 a wave has a third more health in all than the one before, from 20
  a sixth. Past 30 the last twenty come round again, each as big as its place ten waves earlier times 1.09¹⁰.
- **A new tower is worth its tier.** On one monster: Arrow 37 damage a second, Volley 60 (120 on two), Ranger 84,
  Sniper 240, Splitshot 3 × 167, Deadeye 533, Storm 600 on each, Thunder 3 × 750, Laser 1350.
- **Magic ammo** doubles the damage (it was ×3, which made every new tower a step back), aether ammo × 4.5.
  One mineral makes two magic boulders, like the arrows. A map has 480 aether a minute.
- **Ammo reaches every tower in a line.** A tower that has its round lets the rest pass by to the next.
- **Just enough is enough (2026-12-27).** A tower that gets what its panel says never misses a shot. With a single
  round in the breech it did, as rounds do not come evenly: a factory makes them by twos, a splitter hands them out by
  turns, and what came to a loaded tower was used up. Measured with rounds by twos, up to a quarter of the time was lost,
  with 4 at once half. `SimTower.AMMO_MAX` is 4, the least with which every kind of tower keeps firing. The red "!"
  is for a tower that would shoot and has had nothing to shoot with for 1.5 s, not for one between two shots.
- **Only rates that splitters can make (2026-12-27).** They halve and third, so from a mine's 120 a minute (180 with
  water) come 60, 45, 40, 30, 20 and 15, but never 16. Every tower and factory takes such a number, and a test holds it so.
  Attack speed (research, Windrunner Charm, Aura Tower) used to raise what a tower needs, from 15 to 16.7 with the first
  level; now each shot costs less instead and the need stays. The Smelter's steel and aether powder take 60 s a
  batch, not 48: 40 in and 60 out a minute, not 50 and 75, and its powder is just enough for one Arcane Ammo Factory.
- **The road is foreseen.** With anything that blocks held over the road, or the demolisher over a wall, the red
  arrows show the way the monsters would take, and a number by the mouse how many tiles longer that is
  (`SimWorld.road_if`, one search a tile: 1 ms).
- **The second quest asks for a maze** as well as fed towers: twelve tiles more road. Four towers along a
  straight road lose at wave 3, and nothing in the game said why. It lets go after wave 3.
- **The Town Hall shows all that a tier gives.** The list comes out of the catalogue (`BuildCatalog.unlocks`).
- To take pictures of it: `--hold=fence,15,24`, `--hold=demolish,12,25`, `--tier=2`.

## The first waves and the quests (2026-12-23)

The measure is the margin: how many times its health a wave could have before it breaks through
(`tests/balance.gd -- --player=typical --waves=1-10 --solve=95`).

- **An even start.** Wave 3 (Shell, Armored) was the tightest of the first ten for every kind of player, and
  waves 5–7 a stroll. Shell went from 320 to 285 health, Beast 720 → 850, Hunter 210 → 235, Colossus 1100 → 1400.
  The other four stay: Crawler, Runner, Swarm, and Wraith, which is right for a base with one or two Slow Towers.
- **Hard and Brutal build up over eight waves** (`SimWaves.health`). A step of difficulty is 20 % more health, an
  eighth of it in the first wave and all of it from the eighth on. With all of it at once, a typical player on
  Brutal had lost by wave 3: five or six towers have no way to answer 40 %.
- **Where it ends now** (Normal, Hard, Brutal): a typical player at wave 44, 42 and 38, a good one at 45, 44 and
  44, a casual one on Normal at 13. From wave 8 on nothing has changed.
- **The quests ask for what the waves ask for.** Four towers hold wave 1 but let six monsters through in wave 3;
  without an upgrade nobody holds wave 7; one Slow Tower lets six of the eight Wraiths past, two let none; and from
  tier 2 on the waves count on magic ammo, from tier 3 on research. No quest said so. Now there are 22, in this
  order (`SimWorld.QUESTS`):
  1. Miner, Harvester and both materials in a Storehouse. 2. Two Arrow and two Splash Towers, fed, and a maze.
  3. Four of each, and wave 3. 4. Town Hall. 5. Tier 2. 6. Mineral miner. 7. Two Slow Towers, fed.
  8. **Three upgrades.** 9. **Magic ammo:** the factory, a tower set to it, and fed. 10. Tier 3.
  11. Sniper Tower (before the Item Forger, which needs minutes for its first item). 12. Item Forger. 13. An item
  on a tower. 14. **Research.** 15. Tier 4. 16. Aether miner. 17. Water Pump. 18. Water Cannon. 19. Tier 5.
  20. Storm Tower. 21. Two Twinstones, linked (since 0.7.0). 22. Portal.
- A quest is done when its text says so: a tower that shall be fed has to have its ammo. No quest holds back a
  tier; only the waves and the deliveries do. Saved games go on with the same quest (save format 22).
- To look at one: `--quest=magic_ammo --tier=2`.

## Early starts, hungry towers, two kinds of monster and a second rift (2026-12-23)

Four things that give the player more to think about than walls and ammunition. All of them are rules, so they
are there in games begun with 0.6.0 and later.

**Calling a wave early pays** (`SimWorld.early_bonus`). Waiting cost nothing, so it was always right. For the
first 10 seconds after the last monster has fallen the button brings the full sum, then less and less, and
nothing after 90 seconds (`EARLY_FULL_TICKS`, `EARLY_GONE_TICKS`). The sum is 2 + n² / 3 minerals for wave n up
to 30: a miner at first, an upgrade by wave 8, 87 by wave 16. The Town Hall keeps it (`SimWorld.reserve`,
"Stored" in its panel; since 0.8.9, before that the storehouses did), free to spend on anything and apart from what
the next tier needs. Without a finished Town Hall there is no bonus. With AUTO on the next wave comes at once, and pays in full. `StartButton` shows the sum and a
line that shrinks.

**Which towers had no ammunition** (`SimWorld.hungry_towers`). A tower that has a monster in range, is ready and
has no round (or no water) goes hungry; what adds up to less than two seconds in a wave is left out. After the wave
`WaveNotes`, under the wave bar, shows the worst six with their seconds, and a click takes the camera there. The
tower keeps a small still "!" until the next wave; the one that pulses still means "now".

**Splits and Healers** (`SimTraits`, `SimWorld._split`, `_mend`). What a tower aims at did not matter much; now it does.
- *Splits* (waves 11 and 27): where it dies two smaller ones go on, each with 35 % of its health and a fifth
  faster. They do not split again. No tower trait beats it; hitting many at once does.
- *Healers* (waves 17, 24 and 29): two in seven of the wave. Every 1.5 seconds each heals all within 3.2 tiles by 5 %
  of their health: not other healers, and nobody twice however many are near. They have a fifth less health
  themselves. What burns does not heal.
- Towers have a fourth priority, *healers*, which goes for them first and for the one furthest ahead otherwise.
  The margin of a typical player (`--solve=95 --aim=healers`), before there were any, now, and with that priority:
  3.7, 1.8 and 2.9 in wave 17; 1.9, 1.6 and 1.9 in wave 24; 1.5, 1.3 and 1.6 in wave 29.
- The health of those five waves is lowered by about what the trait adds (`SimWaves.whole`). One stone still kills
  none of them, not the young either.
- They look like what they do whatever the wave is called (`MonsterView.HEALER`, `YOUNG`): a brood mother whose sac
  bursts, and a hunched one with a crook and a lamp. Embers stream from it, and the fire in those it heals
  flares up.

**A second rift** (`SimWorld.gates`, `SimTerrain.place_second_gate`). After wave 15 there was nothing new to come.
- It lies on the northern edge, on every map somewhere else: 45 to 75 tiles of road, 13 to 65 of them its own.
- **Six waves of warning.** When wave 15 is beaten the ground cracks, and a banner says SECOND RIFT, WAVE 21. The
  way its monsters will take is drawn as a faint track, and counts from then on: the arrows, the number by the
  mouse (one for each road when they differ) and the rule that no road may be shut. It opens a little more
  for every wave that is beaten.
- **Wave 21 sends every fifth monster that way**, four at the most: missing them is a lesson. From wave 22 on it is
  every other one. Bosses take the old road.
- The answer is to lead that road into the maze. Where it goes past every tower and nothing is done about it, the
  lives are gone in wave 23.
- It is drawn by the same shader as the first (`Rift`, `ground.gdshader`), of which there now are two.
- Older saves have one rift and keep it (save format 23).

**Balance.** With the second road led in, waves 22, 25 and 26 had become easier, as those who come by two roads
never stand in one crowd: Gorger went from 115 000 to 135 000 health, Banshee 50 000 → 53 000, Hellhound
66 000 → 70 000. A typical player then lost at wave 45, 42 and 38 (Normal, Hard, Brutal), a good one at 45, 45 and 44:
as before, or one wave later. A casual one on Normal gets to 17 instead of 13: the young of wave 11 are kills too,
and kills make towers better (without them waves 12 to 16 go exactly as before).

To look at it: `--maze --wave=21 --run=5 --look=10,3,8` (as if the wave had been called five seconds ago), `--seed=42`,
`--shot-delay=4,4.2,4.4` for several pictures from one run, `--fx-test=burst` and `--fx-test=mend`.

## Water Cannon, Portal and minerals (2026-12-23)

- **Minerals never run short.** Nodes never ran dry, but a map had only one mineral node, room for four miners:
  480 a minute for everything. Now it has five (`SimWorld.add_minerals`), 2400 a minute; the four new ones lie out
  toward the edges, in the fog, where a miner has to be connected first. Older saves get them too (save format 20).
- **Water Cannon (tier 4, 20 stone + 20 minerals)** needs no ammo, only a filled pipe beside it: the one exception
  to water being for the Item Forger. Every 3 seconds its jet (range 4.5) carries a monster and all within two
  tiles of it five tiles back along the road; Armored ones and bosses half as far, Immune ones not at all.
  Struck once, a monster has to get four tiles further than it was before a jet can take it again: so any number
  of cannons only delays, and never holds one for ever. It does no damage: it pays where many towers can reach.
  Haste, Range and the three spell items work on it.
- **Portal (tier 5, 500 stone + 500 minerals + 300 aether, one to a game)** lies on the road like a belt. The first
  of a wave that steps into it starts again from the rift, wounds and all, and the Portal closes. It opens by itself
  when that wave is over (or the next one comes), once belts have brought it 100 aether energy again. It goes to each
  monster only once. At the end of the maze it takes the first that would have got through, or a boss (save format 21).
- **Closed, it looks it** (`PortalRig`): the whirl drains away, the crystals go out one by one and settle, and the
  stones sink until a bare floor is left. The crystals and the arms cut into the floor light up as energy comes.
- **Its price is more than a storehouse holds.** Storehouses cost nothing, and in a row they pass on what they get:
  five for the stone, five for the minerals and three for the aether.
- **Storehouses take raw aether.** They did not from 1 December to version 0.5.0, so nobody could pay for a Belt Mk3,
  an Aura Tower, a Thunder Spire or the Portal unless building was free. A test now asks it of every price.
- **They are worth it, not needed.** Waves 21–30 have 1.2 times the health to match them, and so have the endless
  ones, which are made from them. A player who keeps building saw the middle of the forties.
- **The jet** is a fifth kind of ribbon (`Fx.JET`), drawn with all the others, and the nozzle follows the monster
  that it strikes. A washed monster goes on facing the village and struggles against the water. What the Portal takes
  spins down into it, and another body climbs out of the rift: nothing slides across the map.
- **Their sounds** are made by `tools/sounds.py`, out of noise and sines.
- To take pictures of them: the scene `--maze` has a Water Cannon on 12,24 and a Portal on 24,30.
  `tools/pictures.gd` sends a few monsters at each for the web page and stops the clock at the right moment.

## Twinstones (2026-12-25)

- **What goes in at one comes out at its twin** (tier 5, 50 stone + 50 aether each): a belt, a mine, a splitter or a
  factory hands goods to one standing stone, and they rise out of the other, however far away it stands. So a tower
  deep in the maze gets ammo without a line across the monsters' road. A pair costs what a storehouse holds of both.
- **One to one.** A new stone is linked with the one that waits for a twin; "Relink" gives a stone another, and those
  the two had before stand alone again (one that is alone takes nothing). To feed several towers, let a stone stand
  between them, or put a splitter after it: its sides take turns, and a loaded tower is passed by.
- **It has no direction.** Whatever stands beside it may give to it or take from it, goods can go both ways at once,
  and the best mine's 180 a minute get through. A stone stands in the monsters' way like a wall, and walls join it.
- **You see which one it is linked with.** While a stone is selected or pointed at, a bow of light runs over the map
  from the end where goods go in to the one where they come out, with a ring round both (`Bonds`, drawn over
  everything). The dialog and the card that hangs at the mouse show the place where the twin stands, live
  (`TwinView`, a small second camera, 15 pictures a second: at the full rate it cost 2.5 ms a frame), and what its
  goods reach. A click on that picture goes there. While linking, every stone that can be picked has a ring, and the
  links that would break turn red.
- **How it is drawn.** Two whirls like the Portal's (`whirl.gdshader`), closed until both stones stand; signs and
  lamp light up with them (`TwinRig`), and the whirl flares when something passes. On the frozen scene `--maze` a
  frame takes as long with its four stones as without them (15.7 and 15.8 ms on a busy computer).
- **Belts know which end is which** (`_is_exit` in `main.gd`): a line drawn up to the stone where goods come out leads
  away from it, one drawn to the other goes into it, and a splitter turns its back to the first.
- Pairs are saved from format 24 on. The sound of a new link is `link` in `tools/sounds.py`.
- Found on the way: a splitter east of the Portal never fed it, as the Portal had a front like a belt; and of two
  splitters side by side the second had an arrow back to the first, though goods never go back.
- To look at it: `--maze` has pairs on 14,34 and 23,24 (arrows) and on 6,35 and 12,29 (boulders);
  `--maze --select=14,34`, `--hold=none,14,34` (pointed at), `--select=14,34 --hold=link,6,35` (linking).

## Bosses with tricks, research that goes on (2026-12-26)

**A boss was one large monster and nothing more**, and the one in wave 40 walked alone for five to seven minutes. Now
each has a trick (`SimTraits.TRICKS`, `SimWorld._do_tricks`), and none of them touches a wall. They are there in games
begun with 0.8.0 and later (save format 25).
- *Roar* (Warlord, wave 10): every 8 seconds all towers within 3.5 tiles fall silent for 3: no shot, no spell, no
  boost from an Aura Tower. For 1.2 seconds before it rears up and draws breath. Stunned or washed back by a Water
  Cannon it does not roar. So it pays to have towers that reach the road from further off.
- *Brood* (Overlord, wave 20): each time another fifth of its health is gone it calls six young, more than twice as
  fast as itself, each with 3 % of its health. One that gets through costs one life. The Portal lets them pass and waits for the boss.
- *Ward* (Archfiend, wave 30): each time another quarter of its health is gone a shell closes round it. Only hits count
  against it, four for every wave there has been, large or small: quick towers break it, heavy ones waste their blow.
- Brood and ward go by its wounds, not by a clock: slowing a boss down brings no more young to live off.
- **They learn.** The boss of wave 40 roars and calls young, the one of wave 50 calls young and has a ward, and from
  wave 60 on they do all three.
- Their health is lowered by about what the trick adds (`SimWaves.TRICK_WORTH`): Warlord 24 000 → 18 500, Overlord 240 000 →
  220 000. The margin of a typical player (`--solve=95`) in waves 10, 20 and 30 was 1.9, 3.3 and 2.7 and is 2.1, 3.3 and
  2.6. The boss of wave 40 now takes a typical player 3.5 minutes instead of 7, a good one 2.5 instead of 5.
- **How it looks.** The fire in it swells as it draws breath, dust runs out as far as the roar reaches, and silent towers
  stand grey in a wisp of dust, their weapons still. The ward is smoky glass over a fire (`ward.gdshader`): every hit
  opens its cracks further. The health bar shows it as a strip of steel over the red. The young are small ones of its own kind.
- While a boss lives the meter in the wave bar is its health; when it is dead the number is the young that are left.

**Research ended at level V**, by wave 25 for most, and with it the reason to build a bigger factory: a typical and a
good player lost in the same wave. Now *Sharper Steel* and *Drilled Crews* go on for ever (`SimAcademy.ENDLESS`).
- They are paid with what the Smelter makes, three melts and 80 minerals for level VI: 180 steel or 135 iron bars.
  Each level costs 1.35 times the last, and gives as much as the ones before it. The monsters' health grows by a
  fixed share, so nobody holds for ever; the better factory gets further.
- *Watchtowers* stops at V, or every tower would reach the whole map in the end.
- The last node of such a branch always stands for the level to come (VI, VII …). When a branch reaches V the academy
  goes on with one that is not that far, if there is one.
- **Where it ends now** (Normal, Hard, Brutal): a typical player at wave 49, 45 and 45, a good one at 58, 57 and
  54; before, it was 45, 42 and 38, and 45, 45 and 44. A casual one on Normal at 17, as before. The simulated players
  put half a minute, two and six minutes of one Smelter's work a wave into research (`forge` in `tests/balance.gd`): a guess.

To look at it: `--maze --wave=60 --run=14 --wounded=74 --look=6,19,10`, `--fx-test=breath`, `roar`, `brood` and `ward`
(the shell breaking).

## Versions (2026-12-23)

The game updates itself, and a new game starts in the newest version. A saved game gets the fixes but not the new
rules (from 0.8.5 on; before, it always went on in the very version it was made in):

- **The third number is for fixes and small changes** (0.8.4 to 0.8.5). A save goes on in the newest version with the
  same first two numbers, and from then on it belongs to that one. Such a version must read every save of its line and
  must not spoil a game that is going on: no new quests in the middle, nothing that makes a finished maze worthless.
- **The second number is for new rules** (0.9.0): new buildings, waves, quests or balance. Older saves stay in the last
  version of their own line, which is fetched if need be.
- This holds from 0.8.0 on (`Versions.FIRST_PATCHED`). 0.5.1 and 0.5.2 changed the balance, so older saves stay where
  they were made. What a save from 0.8.0 to 0.8.3 meets in 0.8.4 and later: towers keep four rounds, faster towers
  need no more ammo, the Smelter takes 60 s a batch. A shot that was half paid for is lost, once.

- **The app is a shell** (`shell/boot.gd`, a small project of its own) round a pack with the whole game.
  Newer packs (14 MB for both systems, not 75) are fetched to `user://versions/4.7/<version>.pck`. The shell
  mounts the newest, or the one it is asked for on the command line, and starts the title screen or the game.
- **`Updater`** reads `versions.json` on the web page when the title screen opens, fetches in the background,
  checks the pack's SHA-256 and starts it once out of sight. Only then may it be used; one that does not come
  up is put aside (`.bad`) and the version before it goes on. `UpdateCorner` shows it all on the title screen.
- **`Versions`** knows which version runs, which are at hand and which one a save belongs to. Another version is
  another copy of the app: the old one shows the loading screen until the new one is up, and quits. A version that no
  save needs is removed. Saves from before 0.4.0 have no number; the rules are the same, so 0.4.0 plays them.
- Run from source (`tools/start.sh`, "0.3.0+") there is no shell: no updates, and this code plays every save.

What follows from it:

- **Rules may change freely** when the second number does: no save has to be converted. `SimSave.FORMAT_VERSION` is raised when the layout changes, as before.
- **The shell can never be updated**, so what the two rely on in each other must stay. The game: `title.tscn`,
  `main.tscn` and the four variables of `GameSession`; both scenes have children within 20 frames. The shell: the
  orders, the files `up` and `starting`, and the settings `application/config/shell` and `shell_version`.
  All versions share `settings.cfg` and `saves/`, and list each other's saves (`version`, `game`, `saved_at`,
  `summary`).
- **The project settings are the shell's.** What `project.godot` says at start (window, anti-aliasing, splash,
  shader globals) does not come with a pack. A shader that asks for a global which the shell does not have fails,
  and with it everything it draws: new values go through the materials instead. A test holds the shaders to
  the five globals of 0.4.0.
- **A new Godot (4.8) is a new kind of shell.** Its packs stand under "4.8" in the list, and those who have the
  old app get a DOWNLOAD button. The scripts are packed as text so that older packs may run in it too: when
  that has been tried, they can be listed under both.
- `tools/test_updates.py` plays through all of it with the finished app, in home folders of its own.

### The loading screen (2026-12-26)

Another version takes four to six seconds to take over on a fast Mac, and much longer on a slow computer the first
time; all that while there was a picture that did not move. Now a bar fills with fire under the logo (`LoadingScreen`),
from the START button until the game can be seen with all its icons. It is there from 0.8.1 on: 0.8.0 and older still
show their own still picture until a newer one has taken over.
- **`main.tscn` is only a loader now** (`game/loading.gd`). It shows the screen, loads the scripts part by part, and
  puts `play.tscn`, the game itself, in its own place as the current scene. All of it runs within one frame, as the shell
  counts frames to see whether a version works; so the bar is drawn past the nodes (`RenderingServer.force_draw`).
- **What it shows is work that is done:** the scripts are 40 % of it, the world and its models 62 %, the rest are the
  icons, eight at a time (`Thumbnails.came`). The shares are measured on a Mac. Four more frames are drawn behind it.
- **From one copy to the other.** The old one cannot know how far the new one has come, so until that has a window its
  bar is a guess: by the clock, never standing still, never past half. The new one is told when it was started
  (`since=`, which older shells ignore) and goes on from there.
- `force_draw` also wakes everything that waits for a drawn frame: nothing may call `LoadingScreen.work` once the
  icons are being photographed.
- **Behind it, from 0.8.2 on: night over the maze** (`assets/ui/loading_backdrop.webp`, the picture "loading" in
  `tools/poster.gd`). The logo stays in the middle of the screen, where the system's own first picture has it, so the
  picture is aimed high: the bar and the number lie in its sky in windows from 4:3 to 21:9. It is imported lossy (250 kB,
  20 ms to load) and comes out of the dark in 0.3 s, as that first picture is black.
- Developer flags and headless runs start without it. The Windows and Mac machines at GitHub photograph it (`loading-*.png`).

### Saves the game makes by itself (2026-12-27, from 0.8.6 on)

- `main.gd` saves when a wave is beaten, and when the player goes to the title screen, starts again or closes the
  window, if anything has happened since the last save. Developer runs do not, unless they are told to (`--autosave`).
  It takes some 13 ms with 1,900 buildings (352 kB): one frame. A file is written whole beside its place first.
- **Every game has a name** (`run`, in what a save holds beside the world), so its saves belong together. Older saves
  have none: their map and difficulty stand in for it.
- **Old ones go by themselves** (`SimSave.outdated`): three automatic saves of the game that is played stay, the last
  one of each of the seven other games played last, and the thirty newest of the player's own. The time in the file's name tells.
- **F9 and LOAD in a game** go back to the player's own last save of that very game, then to an automatic one. After a
  defeat simply to the last of that game. The title screen lists them all, the automatic ones marked "Auto".

### Volume and flow (0.8.6)

- Music and Sound have a bus each, made in code (`GameSettings.apply_volume`), as a bus layout would be the shell's.
  80 % is how the sounds are mixed; a limiter holds what goes over the top at 100 %. M still mutes everything.
- `SimFlow` counts what a belt or a splitter hands on, over the last twelve gaps between items, so the figure is there
  as soon as the panel opens. The splitter's panel shows it for each side. It is no part of the game's state.

## Builds and the web page (2026-12-22)

- `tools/build.sh` makes `build/Pathforge-mac.zip` (Intel and Apple Silicon), `build/Pathforge-windows.zip`
  and `build/update.pck`. It needs Godot's export templates. The builds are not notarized or signed by a
  known developer, so players get a warning the first time (see README.txt in the zip).
  `tools/exe_icon.py` mends the name of the icon in the Windows program, which Godot 4.7.2 exports wrong:
  without it the taskbar may show a blank icon.
- `tools/release.sh 0.5.0` takes what is new from `game/patch_notes.json`, builds them, tries the pack in the oldest app that players may have,
  publishes all three as a release on GitHub and writes the version, the sizes and the pack on the web page.
  To try the builds first: `tools/release.sh 0.5.0 --build`, then `BUILT=1 tools/release.sh 0.5.0`
  publishes the very same files. `site/` is that page; every push that changes it puts it on
  https://sirfncy.github.io/pathforge/, and with it `versions.json`: then the games out there update themselves.
- `tools/test_builds.sh` lets GitHub build what is pushed and play it on a Mac and a Windows PC, with real
  windows, and says how it went. To GitHub such a run never fails, as it sends a mail for each one that does.
  A PC with an integrated graphics card starts at low quality.
- The cheat list is hidden in builds; the codes themselves still work.

## 0.8.10: belts that do as they are told

- **Lines never mix at a bridge** (`SimWorld.next_of`): a raised belt comes down only onto a belt that leads on from
  it, not onto a line that runs across; there its goods wait. A ground belt climbs a bridge that leads on from it.
- **Bridges turn**, straight from one to the next, and stand over walls, water, belts, pipes and bare ground. They
  can be drawn like belts, and taken away wherever they stand.
- **A belt goes the way it is drawn**, through Wall holes and over bridges too. Drawn past a tower it goes on; it only
  ends in one if it stops beside it. After R the direction is the player's alone. R also turns a belt under the mouse
  while belts are being built.
- A faster belt takes the whole line, with what lies beyond bridges and Wall holes (`SimWorld.belt_line`). CLEAR in a
  belt's panel empties that same line.
- **A full Mk1 belt carried 58 a minute, not 60**: each hand-over costs a tick. Belts are a little faster now, so a
  tower that needs 60 gets 60.
- "NO AMMO" lists a tower only if it was without for two seconds and a tenth of the time it fought.
- Factories hand out what they make one by one, evenly over the batch; the Smelter melts small batches at the same
  rates as before. The Item Forger uses up what it has no room for, so its belts never stop.
- Only belts fill storehouses: refunds are kept in the reserve that the Town Hall shows.
- Items stay on their towers during a wave.
- A life is gone when a house of the village is struck, not before (`Village.lives_shown`).

## 0.9.0: unique monsters, a net of research, the Tree of Life

New rules, so for new games only.

- **Every one of the 30 waves has a creature of its own.** The first eleven kept theirs; the other nineteen are in
  `tools/beasts/later_bodies.gd`, made with the same sculptor and baked with `tools/beasts/bake.gd` (`DRAFT=1` for a
  quick, coarse look). Wave 16 is zombies. The young that a boss calls look like itself, whichever boss it is
  (`MonsterView.BOSSES`). Past wave 30 the last twenty come round again. Bone, iron and fire break in their own way.
- **Tiers come later** (`SimTownHall.TIER_WAVES`): waves 3, 9, 14, 18 and 24. Tier 6 is the last and holds only the
  Portal and the Twinstones, as they bend the rules of the maze. Its quests come last too.
- **The Tree of Life takes the place of the Resource Eater** (`SimLifeTree`, tier 3, one to a game). Belts feed it
  from any side, rarer goods feed it better. Once it has had enough it blooms, and when the wave is beaten the fruit
  is one life. So it never gives more than one a wave, and each fruit takes more than the last. It never refuses goods.
- **The War Academy is a net** (`SimAcademy.NODES`, drawn by `game/ui/research_net.gd`): six lines out from the middle
  and a ring that ties them together. The first step of each line is free and only takes time, the next ones cost one
  kind of goods, the last ones several. It has no belts: the price is taken from what the player has anywhere.
- **Faster towers do not eat more** and neither do upgraded ones: attack speed and upgrades never raise the ammo a tower
  needs, so a line that was enough stays enough.
- **Magic ammo** does more than twice the damage of plain ammo.
- **The Water Cannon** washes less far and has two upgrades at tier 5: *Steam* does damage, *Tide* drenches monsters so
  that every tower hurts them more.
- **An early start pays in kind** (`SimWaves.EARLY`): wood and stone first, then rarer goods, late in the game items and
  now and then a life. The start button shows which.
- **Tower levels** count for more, and the net's hearth line adds to them.
- Two nodes of minerals instead of five. The land is still laid out round all five, so a seed gives the map it always gave
  (`SimWorld.add_minerals`). The second rift is announced from wave 18.
- **Balance** (`tests/balance.sh`, the wave in which each kind of player loses): on Normal casual 19, typical 55, good
  holds out past 60; on Hard 13, 37 and past 60; on Brutal 9, 23 and past 60. Before, it was 17, 49 and 58 on Normal. The
  player there never makes a mistake with a belt, so real ones will not get as far.

## 0.9.1: goods get on only where they belong

- **A belt that ends at the side of a line** (`SimWorld.may_join`): its goods get on if that line carries the same, or
  leads to something that uses them. Otherwise they wait. A splitter in the line still takes everything. A bridge that
  ends at a line running across comes down only if both carry the same goods.
- What a line carries (`goods_of`) and leads to is read from how it is built, not from what lies on it, and is kept
  until something is built, turned or taken away (`_lines_known`): a loaded game answers the same.
- **A raised line that turns to run along over another** keeps to its bridges, the other one to the ground.
- **Drawing belts**: along a line that runs the same way and on from its end; over one that comes against it, over
  water, free nodes and the line's own belts, on bridges (tier 2). A Wall hole that nothing feeds turns to the line.
  Wall holes and splitters can be built under a bridge.
- Checked with some 2600 random layouts of walls, holes, water and lines, a line drawn through each: 4 went wrong, where
  a line crosses itself right after a turn, or two lines want the same tile.

## 0.9.2: bridges over splitters

- A Belt Bridge can stand over a splitter. Drawn to a splitter a belt feeds it; drawn on past it, the belt goes over,
  unless a tower or a belt that leads on lies straight behind it. A bridge that turns over a splitter belongs to the
  line it was built after.
- A line drawn through a Wall hole that is in use the other way goes over it.

## 0.9.3: where the goods go, and whether they are enough

- **The line of what is chosen lights up** (`SimSupply.line`, `view/line_light.gd`): a soft ribbon on its belts and
  bridges that runs with the goods, and corners round the buildings at its ends. A tower shows what feeds it, a belt both
  ways. The older belts that a click would upgrade light up the same way, no longer in yellow.
- **Needed and arriving**: a belt shows how much the towers and factories it leads to use when they all work, a tower how
  much of its ammo arrives. Red only when it is too little and rounds run low; splitters pass full towers by, so little
  may arrive there without anything being wrong ("Full"). Forgers and stores are not counted.
- A watered factory shows the rates it really has, half as much again.
- None of it is part of the game's state: games saved in 0.9 go on.

## 0.9.4: small faults in what one sees

- Icons are photographed again until nothing is cut off by an edge (`Thumbnails.FITS`): wood, stone, minerals, iron and
  aether, and five buildings, had been.
- A tower's level and kills stand beside its priority: the panel is as wide for every tower.
- The announcement of a wave lies under open panels. When the game is over the bars to build with are gone, and LOAD can
  be pressed only if there is a save.

## 0.9.5: faults found by playing at random

Random commands were given to the world, and random clicks, drags, keys and buttons to the whole game.

- **A splitter put on a belt could close the monsters' only way**: they walk over belts, not over splitters. `can_build`
  now checks it as it checks a wall, and the road is found anew.
- **What was paid comes back.** A Mk2 or Mk3 belt (or a Wall hole) that a splitter takes the place of is paid back. A Wall
  hole that runs as fast as its line gives back only what was paid (`SimBelt.paid`): before, it gave aether for nothing.
- A Wall hole made in a wall that already stands takes the speed of its line at once.
- A save keeps a burst that has begun and the boost of Aura Towers. Saves from 0.9 are read as before.
- A wall on a belt before Tier 3 is refused for the right reason. A Water Pump can be demolished by its wheel, and no
  bridge can be built over the wheel.

## 0.9.6: shut-in nodes, a large interface, the last life

- The Tree of Life gives no life in the moment when the last one is lost: the game could go on after a defeat.
- From wave 31 on several of a kind are "Ravagers II", not "Ravager IIs".
- A tower upgrade that is refused names the tier that it needs, and resources instead of minerals.
- An item that finds no free ground near the Town Hall is laid further away. Before, it was gone.
- On about one map in 60 rock and water shut a node in, and no belt could lead out of it. `SimTerrain.open_nodes`
  opens the narrowest place. All other maps are as they were.
- With the interface at 130 or 150 %, the War Academy's panel, the build menu and the title's menu stuck out of the
  screen. They shrink or move now until all of them is in view.
- Many Arrow or Splash Towers that shoot at once no longer take the voices from the other sounds: the shortest
  time between two shots was kept under the sounds' old names.

## 0.9.7: every tower can be heard

- The Slow and Storm Towers and their upgrades fired without a sound: no file had their name. Each has its own now
  (`tools/sounds.py`), as do the Storm Shiv's lightning, the Frost Wave, the Meteor Core and the Plague Flask.
  `_test_sounds_have_their_names` finds a tower without one.
- Burn stops healing, as the game says. It only took on monsters with Regen, and the waves with Healers
  (17, 24 and 29) have none.
- A new sound takes a voice that is free. Before, many shots could cut a boss's roar short.

## 0.9.8: undo and copy

- **Z takes back the last stroke of the mouse** (`SimUndo`): what was built, turned or demolished in it, up to 50 strokes.
  What is put back costs what was given for it and takes its time to build, so a wall taken down and put up again is no
  way round the building time. A tower keeps its kills, ammo and target, and its item if that still lies there. A tower
  that has been upgraded or given an item since it was built stays. The strokes are not part of a save.
- **Q copies the building under the mouse**: another one of it is ready to be built, with the same recipe, or target and
  ammo. Of an upgraded tower it is the one that it was upgraded from.
- What lies in a Storehouse is the player's when it is demolished. Before, it was gone.

## 0.9.9: the land and the health bars

- **Health bars** are slim and a deeper red, short for monsters that come in crowds (`MonsterView.CROWD`), and fade when
  nothing has hurt their owner for a while (`BAR_FADES`): one sees the crowd, not its bars.
- **Meadow**: beds of moss and dry patches in `meadow()`, ferns in the one and grass run to seed in the other
  (`GridView._add_grass`). They lie down for roads and buildings like the grass. The moss reads the noise that the ground
  reads anyway (`MOSS`), and the plants come in large batches: 73 FPS in the maze at 2560×1440 before and after.
- **Road**: darker earth and small stones show where the sand has been walked away.
- **Water**: the wind ruffles it in patches that drift, and from far off its small waves run together, so that the
  picture they are made of is not seen to repeat.

## 0.9.10: a player's list

- **Town Hall tier 2** costs 50 wood and 50 stone (was 100 each) and waits for wave 4 (was 3). So wave 4 is met without
  tier 2, and its Swarm has 145 hit points instead of 165 (measured with `tests/balance.sh`).
- **Auto**: once a wave is beaten the next one comes after `SimWaves.BREATH_TICKS` (10 s). While one is still alive the
  90 seconds between two starts hold as before.
- **Warlord** 14 000 -> 12 500 hit points. Waves that have not come yet in a saved game take the new numbers.
- **Stealth is told of two waves ahead** (`SimWorld.stealth_ahead`): a note under the wave's panel, red with the towers that
  see it until one with Detect stands loaded, then how many do. A click on a tower there chooses it. While nothing sees
  it, a banner says so too when a wave is beaten.
- **Bridges turn in the air** however they are built: a raised belt that ends in the air turns to a bridge or belt begun
  beside it, a raised line can be drawn on from any bridge, and R turns the bridge under the mouse.
- **A belt that climbs a bridge does not feed what is under it** (`SimWorld.climbs`). It counted as the source of the belt
  below, so a splitter beside that one gave it nothing.
- **Patch notes** live in `game/patch_notes.json`, the newest first. The title screen lists them, the corner shows those of
  the version being fetched (from `versions.json`) with a button to change to it, and `tools/release.sh` puts them on
  GitHub and the web page. A version without notes is not released.

## 0.9.11

- **Behemoth** (wave 12) 10 000 -> 8 000 hit points. It heals 2 % a second, so without Burn 160 a second instead of 200.

## 0.9.12

- **Priority: lowest health** (`"weakest"`), by the hit points that are left. Its symbol is the heart, all but empty.
