# TD-Factory

## Koncept
TD-spel (Element TD / Warcraft 3) kombinerat med Factorio-liknande automation med band.
Mac först. Single player nu, multiplayer senare.

## Motor och stil
- Godot 4, GDScript, 3D.
- Kamera: Orthographic, ca 45° rotation och 55–60° lutning. Ej perspektiv.
- Modeller: Blender, importeras som .glb.
- Glöd: WorldEnvironment med glow, partiklar för effekter.

## Speldesign
- Banan är ett rutnät. Torn, band och staket placeras på rutnätet, var som helst.
- Resurser samlas från planetens noder med gruvor. Gruvor matar band.
- Resurser kan kombineras i fabriker via recept. Ett recept per byggnad.
- Staket blockerar aldrig helt. De förlänger vägen. Monster bryter inte igenom.
- Monster kommer i vågor. 15 per runda, 10 rundor. Varje våg har nya monstertyper med mer HP.
- Runda vinns när alla monster är döda, eller när de läckt igenom och spelaren har liv kvar.
- Förlust när antalet läckta monster når gränsen.
- Spelet ska vara svårt.

## Arkitektur (viktigt)
- Simuleringen (vågor, pathing, ekonomi, band, recept, skada) är separat från visningen.
- Simuleringen körs i fast tick-rate, inte i _process-delta.
- Visningen läser simuleringens tillstånd och ritar det.
- Skälet: multiplayer senare blir enklare.

## Arbetssätt
- Gör små steg. Testa varje steg innan nästa.
- Git-commit efter varje fungerande milstolpe.
- Fråga innan större designbeslut.

## Kodstruktur
- `sim/` – ren simulering. `RefCounted`-klasser, inga noder, ingen rendering, ingen `delta`.
  Heltalskoordinater på rutnätet. Allt som ändrar spelets tillstånd går genom simuleringen.
- `view/` – noder som läser `SimWorld` och ritar. Får aldrig ändra simuleringens tillstånd direkt.
- `game/` – limmet: `main.gd` äger `SimWorld`, driver den i fast tick och skickar spelarens kommandon in.
- `tests/` – headless-tester av simuleringen: `./tests/run.sh` (misslyckas även vid skriptfel).

## Beslut
- **Pathing (2026-11-26):** fri bana med fast ingång och utgång. Ett gemensamt flödesfält
  (Dijkstra) från utgången, 8 riktningar: raka steg kostar 10, diagonala 14. Diagonaler får inte
  skära hörn, så två staket snett mot varandra går inte att smita mellan. Ett staket får bara läggas om ingången och alla monster på banan
  fortfarande når utgången. Monsterpositioner är fixpunkt-heltal (1000 enheter per ruta).
- **Torn (2026-11-26):** torn blockerar vägen precis som staket och följer samma regel (vägen får
  aldrig stängas). Skotten är projektiler i simuleringen som söker sitt mål och försvinner om målet
  dör. Tornen siktar på monstret med kortast väg kvar till utgången. Avstånd räknas med exakt
  heltalsrot (`SimWorld.isqrt`).
- **Vågor (2026-11-26):** vågorna kommer på tid oavsett vad spelaren gör (30 s byggtid, sedan en ny
  våg var 35:e sekund, så de kan överlappa). Spelaren har 20 liv för hela spelet, ett läckt monster
  drar ett liv. Vinst när alla 10 vågor är klara med liv kvar. Monstertyperna skiljer sig i HP, fart
  och storlek/form. Vågdata finns i `sim/sim_waves.gd`, utseendet i `view/monster_view.gd`.
- **Ekonomi, steg 1 (2026-11-26):** en resurs, mineraler. Kedjan är nod -> gruva -> band -> fabrik
  -> band -> torn. Gruvor får bara stå på noder och annat får inte byggas på noder. Fabriken har
  ett recept (1 mineral -> 3 ammo) och lagrar in- och utdata. Torn skjuter en projektil per ammo
  och skjuter inte utan. Alla byggnader blockerar monstrens väg. Band bär ett föremål per ruta.
- **Byggkostnad (2026-11-26):** torn kostar mineraler (10 st). Gruvor, band, fabriker och staket
  är gratis. Spelarens kassa är mineralerna i fabrikernas lager, så torn och ammo konkurrerar om
  samma mineraler. Inget startkapital och inga pengar tillbaka när man river.
- **Recept och torntyper (2026-11-26):** andra resursen är metall (egna noder). Produkterna är
  ammo för olika torntyper: gevärstorn tar ammo (1 mineral -> 3 ammo), kanontorn tar granater
  (1 mineral + 1 metall -> 2 granater) och gör områdesskada. Receptet byts genom att klicka på
  fabriken; råvaror ligger kvar, färdiga produkter av gammal sort försvinner. Kanontorn kostar
  15 mineraler + 10 metall. Recept i `sim/sim_recipes.gd`, torntyper i `sim/sim_tower_types.gd`.
- **Grafik (2026-11-26):** Warcraft 3-inspirerat, fantasy med goblin-teknik. Målad terräng i shader
  (`view/shaders/terrain.gdshader`), varmt ljus, skog runt banan, rutnät bara när man bygger.
  Modeller från Kenneys Tower Defense Kit, Nature Kit och Castle Kit (CC0, licensfiler i
  `assets/kenney_*`). `view/models.gd` sätter ihop torn och staket av delarna. Monster från
  Quaternius Ultimate Monsters (CC0, `assets/monsters`), en modell per våg i `view/monster_view.gd`.
- **Gränssnitt och ljud (2026-11-26):** WC3-inspirerat gränssnitt i `game/ui/` (resursfält,
  kommandopanel med byggmeny, infopanel där fabriken visar in -> ut som i Satisfactory).
  Ljudeffekter från Kenneys RPG Audio, Impact Sounds och Interface Sounds (CC0) i
  `assets/audio/sfx`; musik från RandomMind på OpenGameArt (CC0) i `assets/audio/music`.
- **Balans (2026-11-26):** `tests/balance.gd` spelar alla vågor med tre spelstilar (förenklad
  logistik: gruvornas takt går direkt till en kassa). Mål: stark spelare vinner med några liv
  förlorade, medel förlorar runt våg 7–8, svag runt våg 5–6. Utfall vid beslutet: stark vinner med
  11 liv kvar, medel förlorar i våg 8, svag i våg 6. Sen svårighet kommer främst av att vågorna
  överlappar på långa labyrinter och att gruvorna begränsar ammot. Ammoreceptet höjt till 1 -> 4.
  Kör: `godot --headless --path . --script res://tests/balance.gd`.
- **Ammo på band (2026-11-26):** torn skickar aldrig ammo vidare. Ammot köas på bandet framför
  tornet och tas in i takt med att tornet skjuter (bandet står still när tornets magasin är fullt).
  Varje torn behöver alltså sin egen matning. Tornets eget magasin rymmer 10 skott och fylls på
  automatiskt från bandet. Balansbotten räknar med en kö på 5 skott på bandet; stark spelstil
  vinner då med 6 liv kvar.
