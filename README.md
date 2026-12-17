# Shoggothcraft

**[Play in your browser](https://255bits.github.io/shoggothcraft/)** · [Download one offline HTML file](https://github.com/255BITS/shoggothcraft/releases/latest/download/shoggothcraft.html) · [Downloads](https://github.com/255BITS/shoggothcraft/releases) · [The original Singularity Works mod](https://github.com/255BITS/singularity-works)

Pip wants two blocks of copper. You have a pickaxe. Surely nothing bad can happen if you keep doubling production.

[Watch 18 seconds of gameplay, from the first gift to 1,024 tentacles](https://github.com/255BITS/shoggothcraft/releases/download/v1.1.0/shoggothcraft-preview.mp4) · MP4, 17 MB

![Shoggothcraft title screen with Pip in the cove](docs/title.jpg)

A first-person voxel game by **255BITS**. The simulation, collision, world generation, animation, particle inference and scene construction are written in [Odin](https://odin-lang.org/) and compiled to WebAssembly. A small browser host handles WebGL 2, sound, input, menus and saving. All 32 materials are drawn locally. There is no account, install, game launcher or remote inference service.

## Start digging

Hold the mine button on the copper in front of you. Walk forward to collect the loose blocks, then approach the smile on your right and face it. Use the other button to offer a block. The claw reaches for the block and curls around it. Pip gains mass when it passes the teeth. Each favorite adds an extra kilogram and each doubling earns the difference in growth credits. Use the mine button at the smile to buy the upgrade shown.

![The first copper seam, rendered in 4K and reduced for this page](docs/copper.jpg)

| Action | Mouse and keyboard | Standard gamepad |
| --- | --- | --- |
| Move and look | WASD and mouse or arrow keys | Left and right sticks |
| Mine or buy | Left click or X | RT or X |
| Feed, place a block or use the drill | Right click or F | LT |
| Select stack | Wheel, Q / R, 1–9 | LB / RB |
| Jump | Space | A |
| Inventory | E | Y |
| Guard your pack | Hold Shift | Hold right stick down |
| Pause | Esc or P | Menu or B |

On a touchscreen, drag to look, move with the left stick and use the labeled controls. If the browser blocks mouse capture, use click-drag or the arrows. Open Settings to change the vertical field of view, look speed, motion, audio or resolution. Auto keeps the interface at display resolution and adjusts the 3D view to the machine. Native allows up to 4K. On a 4K TV, start with Auto. [Bazzite measurements](docs/testing.md#bazzite-and-firefox)

For your first tentacle, mine 16 natural blocks, give four gifts and buy the first three upgrades. Select the pick again to drill. Every fourth pulse bites twice as wide. The tentacles follow your strongest hit. Hold the drill toward the empty sky to get back to the cove.

The Garden holds 65,536 individual blocks. Land on the surface, fight for a share of the extraction and double the number of mining tentacles up to 1,024. Watch the counters for blocks still held and those already eaten. Nine skies follow. Every order takes twice the previous haul. Pick Rush for faster launches, Pull for faster cuts, Rescue for keepsakes or Smile for a longer catch window. Match Pip’s prediction for a bonus. Aim at a cluster, then tap mine on the returning haul to catch it. Pip remembers your choices. Eventually the masks start voting for one another. At the very end, one seed remains.

| First gift | The Garden |
| --- | --- |
| ![Pip taking copper from the player](docs/gift.jpg) | ![Tentacles wrapping around the Garden](docs/garden.jpg) |

| The growing quarry | Feeding the mouth |
| --- | --- |
| ![Pip and the player cutting separate voxels from the quarry](docs/quarry.jpg) | ![Several arms bringing their blocks to the same jaw](docs/grip.jpg) |

<details>
<summary>See what 1,024 tentacles do to a planet</summary>

![The Garden after just over half its blocks are gone](docs/swarm.jpg)
</details>

## Local play and saves

Use a browser with WebAssembly and WebGL 2. Open the downloadable **shoggothcraft.html** directly to play offline. If you prefer hosting it yourself, unpack **shoggothcraft-web.zip** into a static web server. The hosted game and local file keep separate saves. Save slots are stored in the current browser profile and origin, including the exact terrain, cargo in transit and tentacle assignments. Storage can be restricted in private browsing or for local files. The Horizon edition uses a different save format.

## Build and verify

Use Odin with LLVM's `wasm-ld`, Python 3 and Node.js. The initial build used Odin dev-2026-12-nightly at 709b1cf. Put `odin` on PATH or set `ODIN_ROOT` to its installation directory.

```sh
./build.sh
node qa/models.mjs
node qa/play.mjs --all
node qa/grip.mjs
python3 -m http.server 8146 --bind 127.0.0.1 --directory site
```

Open <http://127.0.0.1:8146/>. The site is written to `site/`, standalone downloads to `dist/`, and test saves to `target/checks/`. The `gh-pages` branch hosts the static files.

The campaign test sends movement, aim and button inputs through the production WebAssembly entry point, saves and resumes mid-run, checks material counts and plays both endings. The model test checks hashes and reference points for each generator. Supply a directory of the original exported `.f32` results to compare every sample. The browser smoke test needs `playwright-core` and Chromium.

```sh
TEST_BROWSER=/path/to/chromium node qa/browser.cjs http://127.0.0.1:8146/
```

[Verification notes](docs/testing.md) include the full browser campaign, simulated controller and touch inputs, save recovery and 4K checks.

## Inside the smile

The [Odin inference code](game/neural.odin) runs all 32 ParticleGAN generators locally when the page opens and indexes 1,536 pairs per model. The game samples those results throughout play. [Mining](game/mining.odin) scores visible targets, steers fractures and assigns tentacles. [Feeding](game/feeding.odin) models cravings, grasp timing and growth. [Pip](game/pip.odin) combines learned curl, gaze and contractions with a traced movement study. [Orbital play](game/journey.odin) uses learned cluster selection and approval. The [soft-body solver](game/physics.odin) runs at 20 fixed steps per second. It integrates damped joints, enforces segment lengths and applies the pull of each load. [Grips](game/grip.odin) reserve actual voxels. Each claw and its cargo use one position until the jaw admits the block. At high populations, groups of fingers share a moving arm. [The renderer](game/skin.odin) interpolates their 3D shapes between steps.

The original training recipes and study are linked in [Credits](CREDITS.md).
