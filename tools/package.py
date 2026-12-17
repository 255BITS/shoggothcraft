"""Ship both a static site and a single page that opens directly from disk."""
from base64 import b64encode
from hashlib import sha256
from pathlib import Path
import re
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

web, site, dist = map(Path, ("web", "site", "dist"))
wasm = (site / "game.wasm").read_bytes()
html = (web / "index.html").read_text()
game_id = sha256(wasm).hexdigest()[:12]
files = {"game.wasm": wasm}
for src in sorted(web.iterdir()):
    if src.name != "index.html":
        files[src.name] = src.read_bytes()
files["ParticleGAN-MIT.txt"] = Path("docs/ParticleGAN-MIT.txt").read_bytes()
files["CREDITS.md"] = Path("CREDITS.md").read_bytes()

# Inline the browser host. Only the WASM download is required after first paint.
def page(markup, local):
    markup = markup.replace('<link rel="stylesheet" href="style.css">', '<style>' + files["style.css"].decode() + '</style>')
    markup = markup.replace('href="icon.svg"', 'href="data:image/svg+xml;base64,' + b64encode(files["icon.svg"]).decode() + '"')
    if local:
        markup = markup.replace('<link rel="manifest" href="manifest.webmanifest">', '')
        markup = markup.replace('<script src="game.js">', '<script>window.SHOGGOTH_WASM="' + b64encode(wasm).decode() + '";</script><script src="game.js">')
    def inline_script(match):
        code = files[match[1]].decode()
        if match[1] == 'game.js':
            code = code.replace("fetch('game.wasm',", f"fetch('game.wasm?v={game_id}',")
        if '</script' in code.lower():
            raise ValueError('Unexpected closing script tag')
        return '<script>\n' + code + '\n</script>'
    return re.sub(r'<script src="([a-z]+\.js)"></script>', inline_script, markup)

offline = page(html, True)
files['index.html'] = page(html, False).encode()
files = {name: data for name, data in files.items() if not name.endswith(('.js', '.css'))}
for name, data in files.items():
    (site / name).write_bytes(data)
(site / ".nojekyll").touch()
offline += '\n<!--\n' + files['ParticleGAN-MIT.txt'].decode() + '\n-->\n'
single = dist / 'shoggothcraft.html'
single.write_text(offline)
bundle = dist / 'shoggothcraft-web.zip'
with ZipFile(bundle, 'w') as z:
    for name, data in sorted(files.items()):
        z.writestr(ZipInfo(name), data, compress_type=ZIP_DEFLATED, compresslevel=9)
(dist / "SHA256SUMS").write_text(''.join(f'{sha256(p.read_bytes()).hexdigest()}  {p.name}\n' for p in (single, bundle)))
print(f"{game_id} · {len(wasm):,} bytes of WASM · {single.stat().st_size:,} bytes for local play")
