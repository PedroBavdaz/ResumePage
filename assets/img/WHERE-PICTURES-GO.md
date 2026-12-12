# Where pictures go

```
assets/img/
├── bg/                       page backgrounds, one per page
├── me/                       your portrait + the About page pictures
├── manifest.json             written by the build script; don't edit by hand
└── gallery/
    ├── street/      thumb/ + full/
    ├── landscapes/  thumb/ + full/
    ├── personal/    thumb/ + full/        (empty so far)
    └── motorsports/
        ├── stills/   one folder per set
        │   ├── angel/   thumb/ + full/
        │   ├── gabe/    thumb/ + full/
        │   └── ...
        └── rollers/  thumb/ + full/
```

## Don't do this by hand

There is a script. Drop a zip in `C:\Users\<you>\Pictures` named after where it
belongs, then run the two commands at the bottom of this file. It resizes,
strips EXIF, writes the manifest and regenerates `photography.html` with the
real dimensions baked in.

Naming tells the script where each zip goes:

| Zip name | Lands in |
|---|---|
| `Street.zip` | the Street division |
| `Landscapes.zip` | the Landscapes division |
| `Rollers.zip` | Motorsports → Rollers |
| `Stills-Angel.zip` | Motorsports → Stills → an album called "Angel" |

So a new rider is just `Stills-TheirName.zip`. No HTML to write.

## What the script does

Every photo is written out twice:

```
stills/angel/thumb/angel-01.jpg     ~40 KB   loads with the page (lazily)
stills/angel/full/angel-01.jpg      ~190 KB  loads only when clicked
```

- **thumb** — 800 px long edge, quality 70
- **full** — 2000 px long edge, quality 72
- **EXIF and GPS are stripped.** Re-encoding drops every tag; the only two
  that survive are the JPEG quantization tables, which are not metadata.
  This matters: street and personal frames otherwise carry the coordinates
  of wherever you were standing, into a public repo.
- **EXIF orientation is applied before resizing**, so a photo shot in
  portrait doesn't come out on its side.
- Files are sorted naturally, so `2-DSC.jpg` comes before `10-DSC.jpg`.

Your originals are never touched and never enter the repo. 141 photos come to
**33 MB** in here, down from 384 MB of originals.

## Adding the Instagram handles

Each stills album currently reads `[ @handle ]`. In `photography.html`, swap
the span for a link:

```html
<span class="credit">[ @handle ]</span>
```
```html
<a class="credit" href="https://www.instagram.com/their_handle/"
   target="_blank" rel="noopener noreferrer">@their_handle</a>
```

Write it **once**, there. The lightbox reads it off that element, so it shows
and stays clickable when a frame is opened full-size. A `<span>` renders as
plain text; an `<a>` renders as a link. Nothing else to change.

Note the script regenerates this file, so add the handles **after** your last
run, or keep them in a list and re-apply.

## Running it

```powershell
powershell -ExecutionPolicy Bypass -File tools\build-images.ps1 -Raw <folder-of-extracted-zips> -Project .
```

```powershell
powershell -ExecutionPolicy Bypass -File tools\build-photography.ps1 -Project .
```

The first reads extracted folders and writes the images plus `manifest.json`.
The second reads the manifest and rewrites the three photography divisions in
`photography.html`, leaving the head, nav, background and footer alone.

## Backgrounds and portraits (still by hand)

`bg/` and `me/` are not generated. See the Background images section of the
main README. Backgrounds want quality 55–60 and under 200 KB — they sit behind
a blur and a tint, so detail there is wasted bytes.
