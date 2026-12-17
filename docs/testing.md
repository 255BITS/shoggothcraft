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
