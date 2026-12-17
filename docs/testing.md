# Browser verification

The test scripts below use the compiled game from the same static directory that goes to GitHub Pages. Use a recent Node.js and resolve `playwright-core` on the module path. Set `TEST_BROWSER` to the path to Chromium. Run from the repository root.

```sh
./build.sh
node qa/models.mjs
node qa/play.mjs --all
node qa/grip.mjs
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

## Gameplay in 1.1

- All 32 generator weights matched their SHA-256 records. The portable test checks five reference pairs per network. A separate comparison to the full training export checked 49,152 pairs, with maximum absolute error below 0.000001.
- The full campaign test mined at least 16 blocks by hand and gave four gifts before the first tentacle. The player drilled 26,654 of the Garden’s 65,536 blocks. Nine skies consumed another 9,207 blocks in 90 orders. The replay reached both endings and went home.
- The contact test sampled every physics step across 35,211 input frames. It checked the first gift, automatic mining, drilling, orbit, and the final seed. It verified every doubling from 1 through 1,024 active tentacles. It checked that Garden cuts always equal held or incoming blocks plus delivered blocks. In a separate idle run, a fully upgraded player stopped mining and the arms finished all 14,910 remaining and pending blocks.
- The test also zeroed individual network outputs in a disposable instance. With the same first gift, Writhe and Pulse changed the crown, Pull and Vortex changed the path and Grip changed the timing. A repeated run with intact outputs matched the first run exactly.
- During the browser campaign the game reloaded after 33,410 Garden cuts. A total of 32,814 blocks had arrived and 596 were in transit. The full state checksum and delivery counts matched. Separate tests compared the cove, Garden and sixth sky with and without reloading mid-grip while varying repaint frequency.
- Chromium exercised mouse capture and mining, keyboard menus, the pack and a continue after a refresh. A synthetic standard gamepad navigated the title and pause menus, mined, walked, looked, opened the pack and changed the field of view. Chromium touch emulation exercised mining, movement, the pack and pause in portrait and landscape.
- The 4K check verified a 3840 by 2160 WebGL drawing buffer and captured title and gameplay frames. The Chromium tests used a software graphics backend. The hardware measurements below used Firefox.

Captured images and replay files are written to `target/checks/`. The game itself sends no telemetry.

## Bazzite and Firefox

The release ran on Bazzite in Firefox 162 with a Radeon 760M. Each test used a disposable profile in a headless Gamescope session at 3840 × 2160, 60 Hz over X11. Other applications were using the GPU. The measurements cover frames on the host. Steam Link, the TV panel and physical controller latency are outside the test.

![Pip carrying blocks from the Garden in Firefox on Bazzite](bazzite/garden.jpg)

### Native 4K comparison

The same 1.0.1 save started each run with 1,024 mining tips, 34,653 Garden cuts and 1,511 blocks in transit. The drill stayed on for a 1.15-second warmup and a six-second sample. The first pair was part of a four-scene test. Two more pairs repeated the Garden alone, reversing the order for the last pair. The [recorded data](bazzite/v1.1.json) includes WebAssembly hashes and separate frame counts.

| Garden run | 1.0.1 mean FPS | 1.1.0 mean FPS |
| --- | ---: | ---: |
| Four-scene test | 43.48 | 51.98 |
| Previous version first | 45.82 | 54.48 |
| New version first | 44.15 | 59.98 |
| **Median of the three means** | **44.15** | **54.48** |

The median improved by 23.4%. The 95th percentile frame interval in 1.1 varied from 17.12 to 33.24 ms. There were still missed frames under load. With Auto enabled, an additional eight-second Garden sample after 3.9 seconds of warmup averaged 59.23 FPS with a 17.12 ms 95th percentile and finished at 3840 × 2160. Auto adjusts the internal resolution to available resources.

The opening, cove and sixth sky in the four-scene test averaged 59.98, 59.98 and 59.99 FPS respectively at native 4K in 1.1. The browser reported zero WebGL errors. The before and after arrays record upgrade level, number of mining tips, Garden cuts, Garden deliveries, drill cuts on the planet, pending deliveries, cove drill cuts and sky cuts. Frame intervals and CPU times use milliseconds.

Earlier 1.0.1 measurements are available for [native 4K](bazzite/native.json) and [automatic resolution](bazzite/auto.json).

## Loading and upgrading

The current site bundles the interface in the page. The WebAssembly module has two retries if a download fails. Run `node qa/browser.cjs http://127.0.0.1:8146/ retry` to simulate two 503 responses and verify a successful third request, mining, saving and continuing.

The browser tests also verify a periodic background save against the live game checksum, a synchronous save on pause and a reload. The offline HTML is tested directly over a file URL.

To test an existing save, extract `game.wasm` from the [1.0.1 web archive](https://github.com/255BITS/shoggothcraft/releases/download/v1.0.1/shoggothcraft-web.zip) into a separate directory. Run `node qa/upgrade.mjs /path/to/old/game.wasm`. This generates inputs at the previous build's pace before restoring its saves in the new module. The test restored the complete 1.0.1 state in the cove, an active Garden and the sixth sky, with 245, 1,483 and one block in transit respectively. Each restored game advanced another three seconds.
