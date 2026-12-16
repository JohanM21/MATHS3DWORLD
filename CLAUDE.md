\\##Purpose : Make a 3D game with Palworld like graphics. This game will allow players to learn maths from beginner level to research level. The map does not need to be full of assets. One maths branch will correspond to one region in the map. I want the style / atmosphere of the map to be like No Game No Life. I will have a character in third person. I want the landscapes to be surreal / weirdcore / dreamcore / philosophical. I will just walk or run in the map and there will be maths problems floating in the air and I will be able to walk to one of these problems and try to solve it. Each region will have a different atmosphere / landscape but it will stay in the No Game No Life / weirdcore range.



\\##Tools : Processor : 12th Gen Intel(R) Core(TM) i7-1255U (1.70 GHz), GPU : Intel(R) Iris(R) Xe Graphics (128 Mo), RAM : 16 Go, Softwares : Blender 5.3, Godot 4.7.2. If you need to install anything you need, ask for permission.



\\##Command Limit: Never execute multi-line bash loops, test coverage suites, or system installation commands without asking for my confirmation first.







\\##Verbal Explanations: Be very brief when explaining the code modifications you make. Instead, add GDScript #comments in the code explaining the modifications you are making.





\\##Efficient Code Testing: You can test the code implementations you make but in a credit efficient way. NEVER use heavy background execution loops or inline multiline bash tests (python -c "...") to verify code without permission.





\\##Coding style :



Code Simplicity : Functionalities should be able to be used together with flexibility.

Modifications : Always ask for my autorization before modifying the code.





\\##Communication



Clarity: In our chat, if you don't understand something in my prompt or have a doubt, don't hesitate to ask me some more information.





\\##Documentation Invariants :



CRITICAL: This CLAUDE.md file acts as the ground-truth system map. if you (the AI) modify important section of the code, you must always ask for permission to update the corresponding section block in this file (CLAUDE.md file) with short and brief sentences. You must keep this file short so that it saves credits and tokens and time.





\\##File(s) :

Engine: Godot 4.7.2 (GDScript). Project lives in `godot/`, main scene currently `godot/scenes/regions/Algebra.tscn` (set back to `scenes/Main.tscn` for Arithmetic Fields).

Asset pipeline: Blender 5.3 run headless (`blender --background --python <script>`) via scripts in `blender/scripts/`, each exporting a `.glb` directly into `godot/assets/models/`.

Character: `godot/assets/characters/Avatar1.vrm` (VRoid Studio), copied to `Avatar1.glb` for Godot's glTF importer (no animations, kept as a fallback). `blender/scripts/retarget_mixamo_animations.py` retargets Mixamo Idle/Walking/Running FBX clips (downloaded "without skin" from mixamo.com) onto the VRM skeleton in world space, baking `Avatar1_animated.glb` with Idle/Walk/Run clips (+ extra `Name=path` clips: StairsUp/StairsDown from the stair FBX; each clip's net hips rise is removed so stair clips loop in place) — this is what `godot/scenes/Player.tscn` instances.

Player controller: `godot/scripts/player.gd` on a `CharacterBody3D` — WASD/arrow-key move, mouse-look via `SpringArm3D`, Space to jump, run by holding Shift or by double-tapping and holding a direction key. Movement direction is latched from camera yaw on first key press so free-look mid-move doesn't change direction. Only the `Avatar1` mesh rotates to face movement; the root body stays fixed to keep the spring-arm camera stable. Idle/Walk/Run clips play from the character's own `AnimationPlayer` (found at runtime), blended 0.2s between states. `controls_enabled` (set false by the maths system while typing) freezes move/jump/run/mouse-look; gravity still applies. Stairs: on a floor steeper than 15° whose collider (or a parent) is in group `stairs`, StairsUp/StairsDown play (speed ×0.75, clip held 0.15 s at landings; floor found by a short ray); `floor_snap` 0.5 keeps the body on ramps going down.

First region (working name "Arithmetic Fields"): `Main.tscn` holds the `WorldEnvironment` (dreamcore sky/fog/glow/SDFGI), a transparent glass "window" ground (`generate_terrain.py` now only bakes a smooth hill mesh; the look is all shader — see Glass ground below), and a distant cathedral. Dust sparkles are a `GPUParticles3D` riding on the Player (not fixed in the world) so they always surround you. Floating islands, abstract props, the horizon castle and the Moon were removed; their generator scripts and `.glb` files are unused.

Cathedral: `blender/scripts/generate_cathedral.py` builds a Notre-Dame-style Gothic cathedral (twin towers, portals, roses, flying buttresses, lead spire, apse, stepped platform) Z-up in real metres, facade toward +Y (= Godot -Z), one mesh with 5 materials (limestone, recess, lead roof, amber + violet emissive glass). Optional `-- --preview <png>` renders a check image. In `Main.tscn` it only needs yaw −64° + scale 2.5 at (-70, 0, 460) for a 3/4 view. `godot/scripts/cathedral.gd` on the node disables fog on its materials (fog washed it into a pink silhouette; `ignore_fog`, `window_glow` exports).

Lighting/materials pass: `Environment_1` uses ACES tonemapping and glow (kept — core look). PERF (tuned for Intel Iris Xe): SSAO, SSIL, SDFGI, SSR and volumetric fog are all OFF in `Main.tscn` (tuning values kept, re-enable = one flag); `Sun` uses 2-split PSSM (`directional_shadow_mode=1`, default 100 m range) with hard shadows (`soft_shadow_filter_quality=0`, shadow size 2048) plus the secondary `FillLight`; in `project.godot` MSAA is off and `max_fps=30`, while 3D render scale stays 1.0 with SMAA (screen_space_aa=2) to keep the night sky sharp. Props and terrain use tuned Principled BSDF roughness/metallic/emission (glossy die, metallic ring, glassy shard/crystal, polished monolith) instead of flat materials.

Night sky: `godot/shaders/night_sky.gdshader` (procedural, no HDRI) drives the sky via a `ShaderMaterial` on `Sky_1` in `Main.tscn` — Hubble-style deep field: dense coloured stars, sparkle stars with diffraction spikes, 8 hand-placed galaxies (spiral, barred, edge-on, elliptical, starburst) plus a field of small ones, tunable via exposed shader params. Main and RegionTemplate blend lossless Eagle, Crab and Orion textures at azimuth/elevation −6°/26°, 112°/32° and 248°/45° (`nebula_brightness`). `twinkle_depth` varies smaller sparkles. `eight_ray_twinkle` controls brightness and ray length on large stars. Shooting stars average one per sky every 16 s (`meteor_interval`, `meteor_brightness`). Both effects use the global shader uniform `sky_time` (`project.godot` → `[shader_globals]`), set each frame by `godot/scripts/sky_time.gd` on `WorldEnvironment`; `TIME` is avoided because it re-renders the sky cubemap every frame. `volumetric_fog_sky_affect = 0` (fog washed out the sky). Keep 3D render scale at 1.0 and SMAA: a lower scale or FXAA blurs the stars.

Glass ground: the terrain reads as a giant transparent window. `godot/shaders/glass_ground.gdshader` is an alpha-blended, unshaded shader — mostly clear (stars show through), turning mirror-like where a reflection is bright or at grazing angles, with faint pane seams. The reflection is a real planar mirror: `godot/scripts/glass_reflection.gd` on a `GlassReflection` SubViewport (in `Main.tscn`) shares the main world, re-renders it from a camera mirrored across the ground plane (Y≈0), and feeds the texture + view-projection matrix to the shader. The script also finds the terrain `MeshInstance3D` at runtime, applies the glass material, and puts it on render layer 2 so the mirror camera skips it (no feedback). Shader uniforms (`base_transparency`, `reflection_gain`, `fresnel_*`, pane params) are set on the SubViewport's `glass_material`. PERF: the mirror camera uses its own sky-less `Environment` (BG_COLOR), so the reflection renders scene geometry only — no second pass of the procedural night sky; the floor still shows the real sky through the glass. That environment copies the main one's tonemap + ambient light so light geometry isn't reflected blown-out white. Reflection renders every frame (no lag) at 0.5 resolution (`resolution_scale`, `update_interval`); this is paid for by keeping the main view's heavy effects off (see Lighting) — don't re-enable them or the mirror cost is no longer covered on Intel Iris Xe.

Maths system (`godot/scripts/math/`, drop-in via one `MathField` node in `Main.tscn`, all tuning in its exports): `math_field.gd` spawns/recycles 12 `scenes/MathProblem.tscn` cards drifting in a 45 m circle (+ cards of each `extra_areas` `math_area.gd` node, sharing one HUD/XP, optional own `generator_script`; cards open only on the player's level, `interact_height` 2.5 m; `floor_probe_height` = how high above its area a card looks for its floor); looking at one (camera cone) from < 3.2 m stops it and opens `math_panel.gd` (code-built CanvasLayer answer box: Enter submit, Esc leave, context hint, symbol palette, hint after a miss, answer revealed in 2D after 3 misses, solved counter). `math_problem.gd` = card behaviour (drift, bob, face camera, floor ray-cast every 0.5 s, fade in/out); visuals = `shaders/math_card.gdshader` + `math_halo.gdshader` (floor circle), shared materials driven by instance uniforms. Legendary problems: tiers >= `legendary_tier` (MathField export, default 3) get a `legendary` instance uniform (holographic foil + breathing border on the card, rays/second hexagon/orbiting beads on the halo), a "✦" title and `Pivot/Sparkles` (GPUParticles3D, 30 particles, only emitting on legendary cards): `legendary_sparkle_process.gdshader` places star sparkles on the card rim + one corner "shiny" glint per cycle (start() writes must be guarded by RESTART_* flags), `legendary_sparkle.gdshader` draws them (instance uniforms don't reach GPU particles, so emission is started/stopped instead of faded). Maths keyboard: `math_input.gd` is a WYSIWYG 2D editor (MathQuill/AsciiMath style: `sqrt(8)`, `root(3)(8)`, `a/b`, `x^2`, `x_1`, `|x|`, `sum_(k=1)^(n)`, `prod`, `int_0^1 … dx`, `lim_(x->0)`, `binom(n,k)`, `!`, functions, `pi`/`inf`/Greek names, `<= -> +-`…; unbracketed scripts hold one term like the parser reads text), drawn by `math_view.gd` (also used read-only for the problem and revealed answer) over the formula tree of `math_box.gd`, which converts to/from the machine text `math_expr.gd` checks. `math_expr.gd` parses/pretty-prints input and checks answers by value (random samples; also roots, Σ/∏, numeric ∫ and lim) + form (number / expanded / monomial / factored / radical). Problems come from a per-region generator with `generate(rng, tier)`: `arithmetic_problems.gd` here (signs, priorities, powers, roots, fractions, simplify/expand/factorize; tiers ♙ cyan / ♘ violet / ♛ gold). PERF: no physics areas, no shadows, visibility ranges; ~0.23 ms GPU total on Iris Xe. XP/levels: `scripts/xp_system.gd` is a small region-agnostic tracker (level, XP, XP-to-next, growth curve); `math_field.gd` awards it XP on a correct answer, scaled by the problem's tier (pawn/knight/queen = more XP for harder problems), and `math_panel.gd` shows a level/XP bar + solved counter top-right plus a brief "LEVEL UP" banner. Not persisted to disk yet. AI chat: the box's "Ask AI" button opens `math_chat.gd` (right-hand column, box slides left; Esc hides it first), a hint-first tutor chat with Claude about the open problem (system prompt holds the problem, reference answer, form, rule; each question carries the answer box). It uses `scripts/ai/ai_client.gd`, a reusable raw-HTTPS Messages API client (`claude-opus-5-5`, effort medium, server-side refusal fallback, history kept append-only); credentials from `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN` or the `ant auth login` sign-in, never stored in the project.


Regions (template): `scenes/regions/RegionTemplate.tscn` is the CORE only (WorldEnvironment + night sky + `sky_time.gd`, Player + Dust, `MathField`); its root `scripts/region/region.gd` applies a `RegionProfile` (`scripts/region/region_profile.gd`: sky, ambient/fog/glow, sun/fill, glass ground, dust, generator, tier colours, `math_area_size`) in `_enter_tree`, finding nodes BY NAME anywhere below (so they can live in a module or the region scene); each section has an `apply_*` toggle, materials/env are duplicated. Look modules: `scenes/regions/modules/OutdoorGlass.tscn` (Sun, FillLight, glass terrain + `GlassReflection`, the Arithmetic look; unused for now). A region = template instance + profile `.tres` in `resources/regions/` + a module and/or its own nodes. Reusable region scripts: `floater.gd` (bob/spin/sway/orbit any prop), `material_swap.gd` (replaces imported .glb materials by Blender name with Godot materials). `MathField.area_size` (rectangle, via `MathProblem.area_point`) keeps cards indoors. Arithmetic Fields (`Main.tscn`) is not on the template yet.

Algebra region ("Hall of Unknowns"): `scenes/regions/Algebra.tscn`, an indoor surreal Gothic castle hall (98 × 28 m, vault apex ~31 m). `blender/scripts/generate_castle_hall.py` builds `assets/models/castle/castle_hall.glb` (architecture + aisle furniture, 10 materials, `HallCollision-colonly` boxes) and the props (chandeliers, chair, table, books, chess pieces, stairs, door, clock); layout constants there must match the shaders/moonlight defaults. Look = Godot shaders swapped in by name: `castle_floor` (diagonal checker marble + carpet + planar mirror via `glass_reflection.gd` on `FloorMirror` + analytic moonlight pools through the open +X windows), `castle_vault` (navy + gold stars), `castle_wall` (ashlar), `castle_marble` (columns, chess), `stained_glass` (eclipses, crescents and ringed planets on −X, solar/lunar roses, open +X), `light_beam` (additive shafts built by `castle_moonlight.gd`). Props float via `floater.gd`; the far portal opens onto the starry void. PERF: no real shadows, no volumetric fog, 5 chandelier OmniLights, one ReflectionProbe (update once); ~13–18 ms GPU on Iris Xe. Profile `resources/regions/algebra_profile.tres` (apply_lights/apply_ground off, nave card area 14 × 80). Problems: `scripts/math/algebra_problems.gd` (linear equations, brackets, fractions, cross-multiplication, 2×2 system, evaluate at a value); the equation goes in the problem's `prompt` (machine syntax with `=`/`,`, shown via `MathExpr.display_prompt` on cards/AI chat and `MathBox.from_prompt` in the answer box), the solution value in `source`, form "number".

Hall chandeliers use twin crystal baskets, staggered candles and `chandelier_crystal.gdshader`. Rebuild both with `generate_castle_hall.py -- --chandeliers-only` or include the hall with `--celestial-only`.

Algebra upper floor: `blender/scripts/generate_greek_temple.py` (imports `generate_castle_hall.py` as a module — its builds are `__main__`-guarded — for materials/primitives/hall sizes) builds `upper_floor.glb` (grand staircase from the far portal: 0.2/0.4 m steps, 6 m wide, out to a turning landing at y 16 and back onto a floor over the vault, top y 33; parapets, hanging rocks), `greek_temple.glb` (open temple, 8 × 15 fluted columns 26 m tall with gilded leaf capitals, stylobate y 34.35, centred z 6, beam roof, ruined inner rows, walkable end steps), `icosahedron.glb` (now unused), `brazier.glb`. Collision: flights are smooth ramps along the nosings, flush with landings; the castle's far-wall collision has a 6 m portal gap. In `Algebra.tscn` under `UpperFloor`: both glbs in group `stairs`, a `BoxOccluder3D` in the floor (occlusion culling on in `project.godot`) hides temple ↔ hall, an open approach, ivory marble steps, embroidered crimson carpet (`royal_runner.gdshader`), curved gilt rails and scroll newels and six crowned torches (`royal_torch.glb`, `RoyalFire.tscn`, amber flames). Rebuild with `-- --stairs-only`. `TempleMathArea` (8 cards); MathField `floor_probe_height` 4. Materials: `TempleStone` → `temple_stone.gdshader`, `TempleMarble` → warm `castle_marble`. Decorative void stairs/pieces were moved aside of the staircase. Temple-only export via `-- --temple-only`.
Lady Justice (temple centre pedestal): `blender/scripts/generate_lady_justice.py` rigs + poses the CC0 Blender Studio human base mesh (`blender/assets/body_female_realistic.blend`; `arm()` derives each grip from the forearm so wrists/elbows stay anatomical), adds procedural chiton, hair, blindfold, scales, sword, rock + plinth (fitted to the pedestal), bakes AO into vertex colour → `lady_justice.glb` (24.85 m in scene, SCALE 5.2 baked then 2× in Godot, 188k tris, box collision). Materials `StatueGold` → `statue_gold.gdshader` (AO patina, fake warm reflections, rim + sheen), `StatueBase` → black/gold `castle_marble`. In `Algebra.tscn`: `UpperFloor/LadyJustice` (faces −Z) + `StatueKey` spot / `StatueFill` omni, no shadows.
Analysis region (start): `Algebra.tscn` > `Analysis`. The upper floor's back rim (z 54, parapet removed) floods into an endless black sea, `scenes/regions/modules/BlackWater.tscn` (surface y 33.08 from z 48, bed 33.0). `black_water.gdshader`: the sky reflection is the sky seen through the water (night_sky `mirror_below_horizon`, set by profile `sky_mirror_below_horizon`), the geometry reflection comes from a 0.5-res `WaterMirror`, and submerged geometry reads as black. `water_ripples.gd` draws footstep/landing/idle rings (16 slots, `add_ripple()`). `glass_reflection.gd` now has camera-height + on-screen gating (hall `FloorMirror` stops above y 31.5), `hidden_paths`, `mirror_occlusion_culling` and `copy_fog`. Cards: `Analysis/SeaMathArea` (10) with `analysis_problems.gd` (derivatives, limits, integrals; `e` = Euler in `math_expr.gd`).

Discrete Maths (desert): `scenes/regions/discrete/Discrete.tscn` uses `shaders/alien_glyphs.gdshader` mode 0 for pillar shafts. Close-up grain fades with distance. Red binary and maths bands shift in rows and columns (`tape_interval`, `tape_glow`). Keep 18/15 UV cells in sync with `generate_discrete_temple.py`.
Desert cave — sand_dunes.gdshader breaks up wind ripples. cave_rock.gdshader shades fractured beds. Rebuild discrete_cave.glb with generate_discrete_temple.py -- --cave-only.
Desert lighting: FireOrange keeps scaled flames upright at the cup. light_shaft.gd aligns each desert_sun.gdshader ribbon and spotlight with sun_slope. ZoneCave uses light haze (0.0025), reduced glow and neutral fill for contrast with warm sun pools.

Geometry & Topology: Algebra.tscn instances GeometryTopology.tscn at (-17,33,-38). geometry_gallery.gd builds the west stairs, glass tunnel and lift shaft. gallery_led pulses lead to geometry_lift.gd (48 m in 9 s, reboard or press E to return). At the upper trefoil, hypermaze.gd builds 25 linked rooms with hypermaze.gdshader and 24 rotating 8.4 m infinity cubes (infinity_cube.gdshader simulates repeated LED reflections). Each cube has a rotating Dyson shell with a counter-rotating neon ring (dyson.gdshader). Amber arrows lead to the lift. EntryMath and CoreMath use geometry_problems.gd. Outer windows face three rotating mechanical irises (iris_lens.gdshader) and suspended capacitor banks.
Hypermaze walls pair processor.gdshader with relay_idol.gdshader portraits. The lift landing and CORE host dance_stage.gd (headset, dance_signal and dance_stage shaders). Rebuild MikuDance.glb via retarget_mixamo_animations.py -- --dance character/miku.vrm "animations/Hip Hop Dancing.fbx" godot/assets/characters/MikuDance.glb using absolute paths.
