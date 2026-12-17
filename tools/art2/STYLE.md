# Art v2 style rules (all CLAUDE PROPOSALS until Tom approves; the Claude Doc "Art direction v2" is the readable version)

Bar: Metroid Prime 1 fidelity and atmosphere, stylized and polished (not photoreal), 60 fps on the
Retroid Pocket Flip 2 (Adreno 650, Godot 4.7.2 Compatibility renderer). Reference touchstones only:
Super Metroid, Zero Mission, Fusion, Prime 1, Prime 2. No Metroid names, characters or designs.

## Six rules
1. Silhouette first. Every room is one big readable shape (vault, well, shaft, canyon). No bare boxes:
   profiles are swept, edges are moulded or bevelled, walls are built in courses with real shadow lines.
2. Three reads. Big form (10 m), medium (1 m: bays, ribs, panels, pipes), small (10 cm: rivets, seams,
   stencils, wear). A surface that lacks one of the three reads as a placeholder.
3. Painted light. Textures carry their own cavity shadow, edge wear and grime. Lightmaps carry strong
   warm/cool contrast: pools of light with real darkness between. Lamps are the brightest things on screen.
   One key colour and one accent per room.
4. Everything has a job. Pipes go somewhere, lamps hang from something, hatches have handles, cables sag.
5. Something moves in every room: steam, blinking lamps, scrolling conduits, fans, dust in light shafts.
6. Surfaces tell the story. Crusader emblems painted out in white by the Order; scorch, leaks, repairs.

## Faction languages
- CRUSADERS (troopship Palmer; theme `cr`, folder crusader): space-gothic steel cathedral. Pointed arches,
  ribbed vaults, buttress frames, octagonal sections, round shafts, blind arcades, quatrefoils.
  Vigil steel #2c3644, bone enamel #d4cab2, aged brass #b28a3c, oxblood #7a211c, night-blue vaults #15254a
  with brass stars. Warm lamp glass #ffd9a0 against cold starlight #9fc8ff.
- THE HUNTER (player: gunship, arm cannon, visor; theme `hn`, folder hunter): continuity with the arm cannon
  Tom approved (bronze plates, coil, cyan charge glow). Graphite under-structure, bronze armour plates,
  thin gold trim, cyan energy/glass #4fe3ff. Rounded, layered, purposeful; reads as one person's tool, kept
  clean. Must NOT resemble any Metroid ship or suit: no helmet-face prow, no orange/red/yellow/green suit scheme.
- THE ORDER (Iconoclasts; theme `od`, folder order): white, blank, text only. Whitewash and white ceramic over
  black iron; austere plain solids (slab, cylinder, cube) with knife edges; no ornament, no images, no symbols.
  Their only decoration is rows of small black lettering in an invented script (never real words, never
  real-world religious text). Harsh white light. Where they have been, others' emblems are painted out white.
- BELIEVERS (planet ruins; later): colour, glaze, lamplight. Glazed tile, glass, bronze, mosaic.
- THE DEMON (later): black slag, shapeless, no made form at all.
- Icons: original allegorical art only, never puzzle pieces or switches, never real-world iconography.

## Technical rules
- Godot space: metres, +Y up, -Z forward. Texture density 256 px per metre. Trim sheets 1024 px wide, U = 4 m.
- Rooms: baked lightmap (tools/art2/bake.py), <= 60k triangles and <= 40 draw calls in view, <= 3 real-time lights.
- Props: real-time lit, AO in vertex colour (tools/art2/prop.py). Ship <= 8k triangles, small prop <= 800.
- Materials by name: `<theme>_<texture>` (files <name>_albedo/_normal/_mask.png + <theme>_env.png sphere map),
  `glow_<hex>_<energy>`, `decal`. Mask: R gloss, G emission, B cavity.
- The Crusader trim sheet (tools/art2/tex_crusader.py) is APPEND-ONLY: new bands go after the last one.
- Label every design idea in docs "Claude proposal".
