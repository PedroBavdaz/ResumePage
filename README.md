# Pedro Bavdaz — portfolio

Static site. No build step, no dependencies, no framework. Open `index.html`
and it runs. See [PLAN.md](PLAN.md) for the design rules behind it.

```
index.html          home — intro + the software / photography split
photography.html    one dense grid, filtered: motorsports / travel / street
software.html       #projects and #jobs
education.html      university, community college, high school, skills
about.html          the longer story, with pictures
assets/css/base.css tokens, reset, type, grid, reveal engine
assets/css/site.css components
assets/js/app.js    behaviour registry: reveals, split, menu, gallery, index
.nojekyll           tells GitHub Pages to serve the files as-is
```

Everything in `[ square brackets ]` is a placeholder. Search the project for
`[ ` to find all of it.

---

## Images: how to keep the site fast

This is the thing that decides whether the site feels instant or sluggish. The
rule: **the grid never loads a full-resolution photograph.** It loads a small
thumbnail. The big file is only fetched when someone actually opens a picture
in the lightbox, and it's dropped from memory when they close it. That's
already wired up — you just have to feed it the right files.

### 1. Export two sizes of every photo

| | long edge | quality | roughly |
|---|---|---|---|
| thumbnail | 800 px | 70 | 40–80 KB |
| full | 2000 px | 72 | 250–450 KB |

2000 px is plenty for the web. Nobody is pixel-peeping a portfolio, and a 6000
px export is 20× the bytes for a difference no one sees on a screen.

**Strip the EXIF** while you export. It can carry GPS coordinates of where the
photo was taken, which for travel and street work often means your hotel or
your house.

### 2. Use AVIF or WebP, with a JPEG fallback

AVIF is usually 30–50% smaller than JPEG at the same quality. Squoosh
(squoosh.app) does this in the browser for free; ImageMagick or `cwebp` does it
in bulk from the command line.

### 3. Drop them into a tile

Replace the placeholder `<span class="ph">` with a real picture. Everything
else about the tile stays the same:

```html
<button class="tile" type="button"
        data-caption="COTA, turn 1, 2025"
        data-full="assets/img/full/cota-01.jpg">
  <picture>
    <source srcset="assets/img/thumb/cota-01.avif" type="image/avif">
    <source srcset="assets/img/thumb/cota-01.webp" type="image/webp">
    <img src="assets/img/thumb/cota-01.jpg" alt="A GT3 car turning in at COTA"
         width="800" height="533" loading="lazy" decoding="async">
  </picture>
  <span class="tile__cap">COTA, 2025</span>
</button>
```

Note there is **no size or span to set**. The `width` and `height` you put on
the `<img>` are the whole story: `app.js` reads them, works out the ratio, and
the layout justifies itself. Drop the inline `style="--ar: …"` that the
placeholders carry — it's only there because placeholders have no real image
to measure.

- `data-full` — the big file. **Only this one is full resolution**, and it is
  requested the moment the lightbox opens and not before.
- `loading="lazy"` — the browser skips thumbnails that are off screen. Leave it
  on everywhere **except** the portrait at the top of the home page, which is
  the first thing people see.
- `width` and `height` — always. Without them the page jumps around as images
  arrive, which is the single most annoying thing a site can do on a phone.
- `alt` — describe the picture. Blank `alt=""` only for pure decoration.

Add the tile to whichever of the three sections it belongs to — `#street`,
`#motorsports` or `#personal` — and update that section's frame count in its
head. Keep the three `<i class="jfill">` elements last inside each `.jgrid`:
they stop the final row from stretching to double height.

### 4. If it ever does get slow

Open DevTools → Network, tick *Disable cache*, throttle to *Fast 3G*, reload.
Sort by size. Whatever is at the top is your problem, and it will be an image.

---

## Background images

Every page has its own background photograph behind a glass sheet. Near the top
of each HTML file:

```html
<div class="bg" aria-hidden="true">
  <img src="assets/img/bg/placeholder.svg" alt="" decoding="async"
       data-page-bg="home">
</div>
```

Swap that `<img>` for your own. Give each page a different one — the
`data-page-bg` attribute is only a label so you can tell them apart.

**Use the responsive version**, so a phone doesn't download a 2000px file:

```html
<div class="bg" aria-hidden="true">
  <picture>
    <source type="image/avif"
            srcset="assets/img/bg/home-1000.avif 1000w,
                    assets/img/bg/home-2000.avif 2000w" sizes="100vw">
    <img src="assets/img/bg/home-2000.jpg"
         srcset="assets/img/bg/home-1000.jpg 1000w,
                 assets/img/bg/home-2000.jpg 2000w" sizes="100vw"
         alt="" decoding="async" data-page-bg="home">
  </picture>
</div>
```

`alt=""` is correct and deliberate — it's decoration, so a screen reader should
skip it.

**Pick the picture carefully.** It sits under text. Busy, high-contrast frames
fight the type; something with a large calm area, or slightly out of focus,
works far better. Export these *softer and smaller* than your gallery files —
**quality 55–60 is plenty** for an image that is partly blurred and tinted
anyway. Target under 200 KB. This is the one image on the page that loads
immediately, so it's the one most able to make the site feel slow.

### How the glass is put together

Three pieces, in `site.css`:

- **`.bg`** — one `position: fixed` layer holding the photo. Note it does *not*
  use `background-attachment: fixed`, which repaints every scroll frame and is
  the usual culprit behind juddery scrolling on iOS. A fixed element is handed
  to the compositor once and left alone.
- **`.bg::after`** — a 26% paper tint over the photo, so type stays readable no
  matter what you put back there. Raise it if a particular photo is too busy.
- **`.sheet`** — the content column. Hairline edge, square corners, paper-toned
  tint. Width is `min(100% - var(--edge) * 2, 86rem)`, so the photo shows down
  both sides.

**On phones the blur is deliberately switched off.** The sheet is still
translucent — that's just alpha compositing and essentially free — but a
full-height `backdrop-filter` over a fixed image while scrolling is the most
expensive thing you can ask a phone GPU to do. At that width there's only a
sliver of photo beside the sheet anyway, so the blur would cost a great deal
and show almost nothing. Real glass switches on at 64rem.

It also degrades properly: browsers without `backdrop-filter` get solid paper,
and so does anyone who has asked their OS for reduced transparency.

### Tuning it

| What | Where | Default |
|---|---|---|
| Band of photo at the sides | `--edge` in `base.css` | `0.75rem`, `clamp(2rem, 5vw, 6rem)` on desktop |
| How frosted | `backdrop-filter: blur(22px)` on `.sheet` | 22px |
| How opaque the sheet is | `color-mix(… var(--paper) 74% …)` | 74% desktop, 94% mobile |
| How much the photo is knocked back | `.bg::after` | 26% paper |

**To turn backgrounds off**, delete the `.bg` div from a page: the sheet simply
sits on the paper colour and everything still works.

## The photography reel (photography.html)

Photography is **one page**. `photography.html` opens on the reel with the four
sections on glass plates, bottom left; clicking a plate expands that section
in place over the reel, with a **Back** button pinned in its sticky bar. There
is no second gallery page to navigate to.

The open section is held in the URL hash (`photography.html#motorsports`), which
costs nothing and buys three things: the nav dropdown from any other page lands
in the right section, the browser's own Back button works, and a link to one
section is shareable. Without JavaScript nothing is hidden and all four sections
simply stack down the page.

**This is also why the page is cheap.** A closed section is `display: none`, and
a lazy image inside a hidden element is never fetched — so the hub costs five
requests, not 141. The thumbnails for a section load the first time you open it.

### Section views are generated

Everything between the `<!-- VIEWS:START -->` and `<!-- VIEWS:END -->` markers
in `photography.html` is written by `tools/build-photography.ps1`. Edit the
Instagram handles inside that block if you like, but **re-apply them after a
rebuild** — the generator overwrites the whole region. Anything outside the
markers (the reel, the masthead, the plates, the lightbox) is left alone.

Under the plates sits the **More on my Instagram** link (`.more`) pointing at
`@not.slavko`. It is outside the generator's markers, so a rebuild leaves it
alone — edit it in `photography.html` directly. It deliberately does not say
"personal page", which would collide with the **Personal** section plate
right above it.

### Why albums crop and the big grids don't

The street, landscapes and rollers grids are justified: tiles are sized from
their aspect ratio so each row is flush and nothing is cropped. That is right
for one long gallery, but in a six-to-nine frame album it leaves a ragged
bottom edge — a stray tall frame, a half-empty last row.

So an album uses a different layout: fixed columns, every cell the same height,
images cropped with `object-fit: cover`. Every row is full width, so the album
is always a clean rectangle however many frames it holds. The generator sets
`--cols` per album to whatever leaves the fullest last row (6→3, 7→4, 8→4, 9→3).
**Nothing is lost to the crop** — the lightbox still opens the whole uncropped
frame.

### Building the reel from an edit

`tools/build-reel.ps1` takes a full-quality export and produces everything the
page needs — a silent MP4, a silent WebM, and a poster frame cut from the video
itself — then points `photography.html` at all three. It needs **FFmpeg** on
PATH.

```
powershell -ExecutionPolicy Bypass -File tools\build-reel.ps1 -Source "C:\path\to\edit.mp4" -Project .
```

Useful switches: `-Duration 15` to cut a shorter loop, `-Start 4` to skip an
intro, `-Crf` / `-VpxCrf` to trade size against quality (higher = smaller).
The script refuses to upscale and reports the final sizes, warning if the pair
lands over 12 MB.

Audio is always stripped: the `<video>` is muted, so a sound track is weight
no one can hear.

### Adding the reel by hand

The `<video>` ships with **no `<source>` at all**, so the markup by itself can
never start a download. Put your files in `assets/video/` and fill in the two
empty attributes near the top of `photography.html`:

```html
data-mp4="assets/video/reel.mp4"
data-mp4-sm="assets/video/reel-sm.mp4"
```

They are empty on purpose. Naming a file that isn't there makes every single
visit fetch a 404.

### What to export

| | |
|---|---|
| Resolution | 1920×1080 for the desktop file, 1280×720 for the phone one |
| Length | 15–25 s, cut to loop cleanly |
| Frame rate | 24–30 fps |
| Size | **Under 6 MB desktop, under 3 MB phone** — one file is fetched, never both |
| Audio | **Remove the audio track entirely.** It's muted, so it's pure weight |
| Format | MP4 (H.264) only — see below |

**Why no WebM.** The obvious move is to ship VP9/WebM alongside, and the build
script did at first. Measured on this footage it lost: 2% smaller at 1080p and
15% *larger* at 720p. Every current browser plays H.264, so a second format
would just be a file in the repo nobody is better off downloading. Worth
re-measuring if the footage ever changes character.

### When it refuses to play, on purpose

`reel()` in `app.js` attaches the source only if both of these pass:

- **Not** `prefers-reduced-motion`
- **Not** save-data, and not a connection reporting 2g/3g

Being on a phone is deliberately *not* one of them — phones get the reel
too, on the lighter file.


## Videography

The fifth section on the photography hub. Source edits live outside the repo;
`tools/build-videos.ps1` transcodes a whole folder of them into web-sized MP4s
with a poster each, and writes `assets/video/work/manifest.json`, which
`build-photography.ps1` turns into the view.

```
powershell -ExecutionPolicy Bypass -File tools\build-videos.ps1 -Source "C:\path\to\ALLEDITS" -Project .
powershell -ExecutionPolicy Bypass -File tools\build-photography.ps1 -Project .
```

The first run took 1.22 GB of originals down to 74 MB: 4K and 1080p sources
capped to a 1280px **long edge** (half these films are shot portrait, so a
blanket "1280 wide" would have enlarged those rather than shrinking them).

**Audio is kept here**, unlike the background reel — these are films someone
came to watch, not decoration. They are re-encoded to 128k AAC; several
arrived carrying lossless FLAC.

### Cost to the page

A visitor who opens Videography downloads **the posters only** (~0.6 MB for
all twelve). No film is fetched until its card is clicked, and closing the
player removes the <source> and calls load() — without that teardown a
closed player goes on buffering in the background.

### Cards are always landscape

The photo grids justify by aspect ratio; the film grid deliberately does not.
A mixed portrait/landscape grid of video cards reads as a mistake rather than
a composition, so every card is a uniform 16:9 and portrait posters crop to
fit. **The film itself is never cropped** — the player uses object-fit:
contain`, so a portrait film letterboxes at its true shape.

### Films shot sideways

Four of these were stored 1080×1920 with the picture and the burnt-in titles
running across the long edge — sideways, with no rotation flag in the file for
FFmpeg to pick up. They are turned a quarter rotation during the encode, so
what ships is real 1280×720, not a portrait file squeezed into a landscape box.

Which films turn, and which way, is declared in `tools/rotate.txt` (one
`fragment  ccw|cw|180` per line) rather than hardcoded, so it survives a
rebuild. Check a guess on a single frame before paying for a full encode:

```
ffmpeg -i SRC -ss 3 -vf "transpose=2,scale=480:-2" -frames:v 1 test.png
```

`transpose=2` is counter-clockwise, `transpose=1` clockwise. Get it backwards
and the shot comes out upside down, which is obvious in the test frame.

`-Only <fragments>` re-encodes just the films named and keeps every other
row in the manifest, so fixing one does not mean rebuilding all twelve.

**Maha is genuinely portrait** and is left alone — it is shot that way, not
stored that way.

### Titles
### Titles and running order

Neither is taken from the filenames, and neither lives in the HTML - the
generator overwrites that region on every build. Both are plain lists in
`tools/`, so a rename or a reshuffle costs a rebuild, never a re-encode:

| file | holds |
|---|---|
| `tools/titles.txt` | `slug = Title`. Only the films whose filename is wrong or meaningless need a line; the rest fall back to the filename |
| `tools/order.txt` | one slug per line, best first. Anything unlisted still appears, after the listed ones, in manifest order |
| `tools/rotate.txt` | which films are stored sideways, and which way they turn |

Slugs come from `assets/video/work/manifest.json`. All three warn on a slug
they do not recognise rather than silently doing nothing, which is what
catches a typo after a film is renamed.

One wrinkle worth knowing: PowerShell `Sort-Object` is **not stable**, so the
unlisted films would otherwise shuffle between builds. The ordering sorts on
manifest position as a tiebreak to keep output identical run to run.
the page**. That's why the poster is a real landscape frame rather than a
placeholder: nothing is missing, it just doesn't move. It also pauses when the
tab is hidden rather than decoding frames nobody is looking at.

To change the still, point `poster=""` at any file in `assets/img/`.

## Video

**Do not put video files in the repo.** GitHub Pages has a soft 1 GB site limit
and a 100 GB/month bandwidth limit, it won't serve byte-range requests well, and
one 200 MB clip can blow through your allowance in an afternoon. It also makes
`git clone` miserable forever, because git keeps every version you ever pushed.

Upload to YouTube or Vimeo and embed. The catch is that a normal embed pulls in
around 1 MB of player JavaScript *per video* whether or not anyone presses play.
Avoid that with a **facade**: show your own poster frame, and only build the
iframe on click.

```html
<button class="tile" type="button" data-cat="motorsports"
        data-video="dQw4w9WgXcQ" data-caption="Race edit, 2025">
  <img src="assets/img/thumb/race-edit.jpg" alt="Still from the race edit"
       width="800" height="450" loading="lazy" decoding="async">
  <span class="tile__cap">Race edit &mdash; 2:14</span>
</button>
```

Then in `app.js`, inside the lightbox's `full()` function, add a branch before
the image one:

```js
if (tile.dataset.video) {
  const f = document.createElement("iframe");
  f.src = "https://www.youtube-nocookie.com/embed/" + tile.dataset.video + "?autoplay=1";
  f.allow = "accelerometer; autoplay; encrypted-media; picture-in-picture";
  f.allowFullscreen = true;
  f.width = 1280; f.height = 720;
  f.style.cssText = "width:min(100%,78rem);aspect-ratio:16/9;height:auto;border:0";
  return f;
}
```

Cost until someone clicks: one poster image. `youtube-nocookie.com` also keeps
YouTube from tracking visitors who never press play.

**Short silent clips** (a few seconds, background texture) are the exception —
those belong in the repo as a muted MP4, under about 2 MB:

```html
<video src="assets/vid/clip.mp4" poster="assets/img/clip.jpg"
       muted loop playsinline preload="none" width="1280" height="720"></video>
```

`preload="none"` matters: without it the browser starts downloading the video
immediately, on mobile data, for a clip nobody asked to watch.

---

## Hosting on GitHub Pages

```powershell
git init; git add -A; git commit -m "Portfolio"
```

```powershell
git remote add origin https://github.com/PedroBavdaz/REPO-NAME.git; git branch -M main; git push -u origin main
```

Then **Settings → Pages → Source: Deploy from a branch → `main` / `(root)`**.

Name the repo `PedroBavdaz.github.io` and the site is at
`https://pedrobavdaz.github.io`. Any other name puts it at
`https://pedrobavdaz.github.io/REPO-NAME/`.

### Before you push

- `assets/Pedro_Bavdaz_Resume.pdf` is linked from the About page and **contains
  your phone number**. Anything in a public repo is public and gets scraped. If
  you'd rather not publish it, delete the file and the "Resume — PDF" row in
  `about.html`, or export a version of the PDF without the phone number.
- Strip EXIF/GPS from the photographs (see above).
- Fill in or delete every `[ placeholder ]`.
