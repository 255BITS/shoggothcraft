# Browser verification

The test scripts below use the compiled game from the same static directory that goes to GitHub Pages. Use a recent Node.js and resolve `playwright-core` on the module path. Set `TEST_BROWSER` to the path to Chromium. Run from the repository root.

```sh
./build.sh
node qa/models.mjs
node qa/play.mjs --all
python3 -m http.server 8146 --bind 127.0.0.1 --directory site
```

In another terminal with the server running, use the following commands. The browser scripts accept an optional first argument with the URL of a matching hosted build.

```sh
node qa/browser.cjs
node qa/devices.cjs
node qa/journey.cjs
node qa/tv.cjs
node qa/browser.cjs "file://$PWD/dist/shoggothcraft.html" offline
```

## What these checks covered in 1.0

- All 32 generator weights matched their SHA-256 records. The portable test checks five reference pairs per network. A separate comparison to the full training export checked 49,152 pairs, with maximum absolute error below 0.000001.
- The scripted input sequence dug the first four gifts, paid for every island upgrade and unlocked the first tendril after at least 16 hand cuts. The Garden lost 65,536 individual cells, of which the player removed 26,329 on this route. Nine skies consumed 9,207 additional cells over 90 rounds. Both choices were played, followed by a return home.
- The browser campaign replays that input stream through the production WebAssembly module. It repaints selected moments and checks a full page reload after 35,076 Garden cuts. 33,593 blocks had arrived and 1,483 were in transit. The full state checksum, cargo and extraction counts matched after restore. No test grants currency or writes new terrain.
- Chromium exercised mouse capture and mining, keyboard menus, the pack and a continue after a refresh. A synthetic standard gamepad navigated the title and pause menus, mined, walked, looked, opened the pack and changed the field of view. Chromium touch emulation exercised mining, movement, the pack and pause in portrait and landscape.
- The 4K check verified a 3840 by 2160 WebGL drawing buffer and captured title and gameplay frames. These tests used a software graphics backend. Frame rate, latency, hardware-specific controller mappings and phone ergonomics need measurement on the actual device.

Captured images and replay files are written to `target/checks/`. The game itself sends no telemetry.

## Bazzite and Firefox

Version 1.0.1 was tested in Firefox 162 on a Radeon 760M with an isolated profile and a headless 3840 × 2160 Gamescope session at 60 Hz using X11. The host already had other GPU activity. These are browser frame intervals on the host. A physical controller, TV panel, Steam Link encoding and network latency are outside the measurement.

![The 1,024-tip Garden in Firefox on Bazzite](bazzite/garden.jpg)

| Scene | Mode | Mean fps | 95th percentile frame time |
| --- | --- | ---: | ---: |
| Copper seam | Native 4K | 58.49 | 17.14 ms |
| Cove with 128 tips | Native 4K | 54.64 | 33.22 ms |
| Drilling with 1,024 tips | Native 4K | 40.82 | 33.42 ms |
| Sixth sky with 1,024 tips | Native 4K | 59.98 | 17.12 ms |
| Drilling with 1,024 tips | Auto on a 4K output | 58.84 | 17.12 ms |

The [native samples](bazzite/native.json) used a 1.15-second warmup and six seconds of measurement per scene. [Auto](bazzite/auto.json) had a 3.9-second warmup and a seven-second sample. It finished at 3148 × 1771 internally. Other GPU activity varied between runs, so the rows describe observed sessions. The Garden can reach 60 fps at native 4K with the GPU to itself. The auto test finished with 3,043 individual blocks still flying.

For both data files the before and after arrays contain the upgrade level, active tips, Garden cuts, Garden deliveries, player drill cuts on the planet, blocks in flight, cove drill cuts and sky cuts. The timings are in milliseconds. The render loop stepped the production game with normal inputs and loaded saves from the previous release. All frames kept the same physics rate. The browser returned zero WebGL errors at each checkpoint.

## Loading and upgrading

The current site bundles the interface in the page. The WebAssembly module has two retries if a download fails. Run `node qa/browser.cjs http://127.0.0.1:8146/ retry` to simulate two 503 responses and verify a successful third request, mining, saving and continuing.

To test an existing save, extract `game.wasm` from the [1.0.0 web archive](https://github.com/255BITS/shoggothcraft/releases/download/v1.0.0/shoggothcraft-web.zip) into a separate directory. After the full input test run `node qa/upgrade.mjs /path/to/old/game.wasm`. The upgrade check restored the entire 1.0.0 state in the cove, an active Garden and the sixth sky, with 245, 1,483 and one block in flight respectively. Each restored game advanced another three seconds.
