param([string]$Project)

# Writes the four section views of photography.html from assets/img/manifest.json.
# Everything outside the VIEWS:START / VIEWS:END markers is left alone.

$rows = Get-Content (Join-Path $Project "assets\img\manifest.json") -Raw | ConvertFrom-Json
$sb = New-Object System.Text.StringBuilder
function Add-Line($t) { [void]$sb.Append($t).Append("`n") }
function Pad2($n) { "{0:d2}" -f $n }

function Tile($r, $alt, $cap, $indent) {
  $p = "assets/img/$($r.path)"
  $indent + '<button class="tile" type="button" data-full="' + $p + '/full/' + $r.file + '"' +
  ' data-caption="' + $cap + '">' +
  '<img src="' + $p + '/thumb/' + $r.file + '" width="' + $r.w + '" height="' + $r.h + '"' +
  ' alt="' + $alt + '" loading="lazy" decoding="async">' +
  '<span class="tile__cap">' + $cap + '</span></button>'
}

# Columns for an album collage: whichever of 3 or 4 leaves the fullest last
# row, so the block comes out a clean rectangle. 6 -> 3, 7 -> 4, 8 -> 4, 9 -> 3.
function Cols($n) {
  if ($n % 3 -eq 0) { return 3 }
  if ($n % 4 -eq 0) { return 4 }
  if (($n % 4) -ge ($n % 3)) { return 4 } else { return 3 }
}

function Fills($indent) {
  $indent + '<i class="jfill" aria-hidden="true"></i><i class="jfill" aria-hidden="true"></i><i class="jfill" aria-hidden="true"></i>'
}

# Every view opens with the same bar: back out to the plates, then the title.
function ViewOpen($id, $title, $count) {
  Add-Line "<section class=`"view`" id=`"$id`" data-behavior=`"gallery`" aria-label=`"$title`">"
  Add-Line '  <div class="view__bar">'
  Add-Line '    <a class="back" href="#">Back</a>'
  Add-Line "    <h2>$title</h2>"
  Add-Line "    <span class=`"label`">$count frames</span>"
  Add-Line '  </div>'
  Add-Line '  <div class="view__body wrap">'
}
function ViewClose() {
  Add-Line '  </div>'
  Add-Line '</section>'
  Add-Line ''
}

function PlainView($id, $title, $set, $alt, $cap) {
  ViewOpen $id $title (Pad2 $set.Count)
  Add-Line '    <div class="jgrid">'
  $i = 0
  foreach ($r in $set) { $i++; Add-Line (Tile $r "$alt $i" $cap '      ') }
  Add-Line '    </div>'
  ViewClose
}

PlainView 'street' 'Street' ($rows | Where-Object { $_.division -eq 'street' }) `
          'Street photograph' '[ city, year ]'

$land = $rows | Where-Object { $_.division -eq 'landscapes' }
if ($land.Count) { PlainView 'landscapes' 'Landscapes' $land 'Landscape' '[ place, year ]' }

# ----------------------------------------------------------- motorsports ----
$stills  = $rows | Where-Object { $_.division -eq 'motorsports' -and $_.album -eq 'stills' }
$rollers = $rows | Where-Object { $_.division -eq 'motorsports' -and $_.album -eq 'rollers' }
$sets = $stills | Group-Object slug | Sort-Object Name

ViewOpen 'motorsports' 'Motorsports' (Pad2 ($stills.Count + $rollers.Count))
Add-Line '    <div class="tabs" data-behavior="tabs">'
Add-Line '      <div class="tabs__bar" role="tablist" aria-label="Motorsports albums">'
Add-Line '        <button class="tab" type="button" role="tab" id="tab-stills" aria-controls="panel-stills" aria-selected="true">Stills</button>'
Add-Line '        <button class="tab" type="button" role="tab" id="tab-rollers" aria-controls="panel-rollers" aria-selected="false">Rollers</button>'
Add-Line '      </div>'
Add-Line ''
Add-Line '      <div class="tabs__panel" id="panel-stills" role="tabpanel" aria-labelledby="tab-stills">'
Add-Line '        <!-- Two levels of the same idea: each album is a collage of its own'
Add-Line '             frames, and the albums themselves tile across the page. Each'
Add-Line '             collage is its own lightbox group, so the arrows walk one'
Add-Line '             person and stop. -->'
Add-Line '        <div class="albums">'
foreach ($g in $sets) {
  $t = $g.Group[0].albumTitle
  Add-Line '          <section class="album">'
  Add-Line '            <div class="album__head">'
  Add-Line "              <h3>$t</h3>"
  Add-Line '              <!-- swap this span for: <a class="credit" href="https://www.instagram.com/HANDLE/" target="_blank" rel="noopener noreferrer">@HANDLE</a> -->'
  Add-Line '              <span class="credit">[ @handle ]</span>'
  Add-Line "              <span class=`"label`">$(Pad2 $g.Count)</span>"
  Add-Line '            </div>'
  Add-Line "            <div class=`"jgrid`" style=`"--cols:$(Cols $g.Count)`">"
  $i = 0
  foreach ($r in $g.Group) { $i++; Add-Line (Tile $r "$t, frame $i" "$t $(Pad2 $i)" '              ') }
  Add-Line '            </div>'
  Add-Line '          </section>'
}
Add-Line '        </div>'
Add-Line '      </div>'
Add-Line ''
Add-Line '      <div class="tabs__panel" id="panel-rollers" role="tabpanel" aria-labelledby="tab-rollers" hidden>'
Add-Line '        <div class="jgrid">'
$i = 0
foreach ($r in $rollers) { $i++; Add-Line (Tile $r "Rider, frame $i" '[ rider, place ]' '          ') }
Add-Line (Fills '          ')
Add-Line '        </div>'
Add-Line '      </div>'
Add-Line '    </div>'
ViewClose

# -------------------------------------------------------------- personal ----
ViewOpen 'personal' 'Personal' '00'
Add-Line '    <p class="label">[ No frames here yet. Drop them in assets/img/gallery/personal/ and rebuild. ]</p>'
ViewClose

# ----------------------------------------------------------- videography ----
# Built from assets/video/work/manifest.json, written by tools\build-videos.ps1.
$vman = Join-Path $Project "assets\video\work\manifest.json"
if (Test-Path $vman) {
  # ForEach-Object forces enumeration. @(ConvertFrom-Json) alone would hand
  # back ONE element holding the whole array, because the cmdlet emits the
  # array as a single object rather than streaming it.
  $films = @(Get-Content $vman -Raw | ConvertFrom-Json | ForEach-Object { $_ })

  # Display titles come from tools\titles.txt, overriding the ones the video
  # build derived from filenames. Kept here rather than in the manifest so
  # renaming a film costs nothing - no re-encode, just a rebuild.
  $titleFile = Join-Path $PSScriptRoot "titles.txt"
  if (Test-Path $titleFile) {
    $named = @{}
    foreach ($line in Get-Content $titleFile) {
      $s = $line.Trim()
      if (-not $s -or $s.StartsWith("#")) { continue }
      $kv = $s -split '=', 2
      if ($kv.Count -lt 2) { continue }
      $named[$kv[0].Trim()] = $kv[1].Trim()
    }
    $unknown = $named.Keys | Where-Object { $_ -notin $films.slug }
    if ($unknown) { "WARNING: titles.txt names unknown slug(s): $($unknown -join ', ')" }
    foreach ($film in $films) {
      if ($named.ContainsKey($film.slug)) { $film.title = $named[$film.slug] }
    }
  }

  # Running order comes from tools\order.txt, not from the filenames. A film
  # that is not listed keeps its manifest position but sorts after every
  # listed one, so adding a film can never silently drop it from the page.
  $orderFile = Join-Path $PSScriptRoot "order.txt"
  if (Test-Path $orderFile) {
    $rank = @{}
    $i = 0
    foreach ($line in Get-Content $orderFile) {
      $s = ($line -split '#', 2)[0].Trim()        # strip trailing comments
      if (-not $s) { continue }
      if (-not $rank.ContainsKey($s)) { $rank[$s] = $i; $i++ }
    }
    $missing = $rank.Keys | Where-Object { $_ -notin $films.slug }
    if ($missing) { "WARNING: order.txt lists unknown slug(s): $($missing -join ', ')" }
    # Sort-Object is NOT stable, so the unlisted films - all tied at
    # MaxValue - would come out in an arbitrary order that changes between
    # runs. The manifest position is the tiebreak.
    $pos = @{}
    $k = 0
    foreach ($film in $films) { $pos[$film.slug] = $k; $k++ }
    $films = $films | Sort-Object `
      @{ Expression = { if ($rank.ContainsKey($_.slug)) { $rank[$_.slug] } else { [int]::MaxValue } } },
      @{ Expression = { $pos[$_.slug] } }
  }

  Add-Line "<section class=`"view`" id=`"videography`" data-behavior=`"films`" aria-label=`"Videography`">"
  Add-Line '  <div class="view__bar">'
  Add-Line '    <a class="back" href="#">Back</a>'
  Add-Line '    <h2>Videography</h2>'
  Add-Line "    <span class=`"label`">$(Pad2 $films.Count) films</span>"
  Add-Line '  </div>'
  Add-Line '  <div class="view__body wrap">'
  Add-Line '    <div class="films">'
  foreach ($f in $films) {
    $mins = [int]([Math]::Floor($f.seconds / 60))
    $secs = [int]([Math]::Round($f.seconds % 60))
    $len = "{0}:{1:d2}" -f $mins, $secs
    $t = $f.title -replace '"', '&quot;'
    Add-Line ('      <button class="tile film" type="button"' +
      ' data-film="assets/video/work/' + $f.file + '"' +
      ' data-poster="assets/video/work/poster/' + $f.poster + '"' +
      ' data-name="' + $t + '" data-len="' + $len + '">' +
      '<img src="assets/video/work/poster/' + $f.poster + '"' +
      ' width="' + $f.w + '" height="' + $f.h + '"' +
      ' alt="Still from ' + $t + '" loading="lazy" decoding="async">' +
      '<span class="film__play" aria-hidden="true"></span>' +
      '<span class="film__meta"><span class="film__name">' + $t + '</span>' +
      '<span class="film__len">' + $len + '</span></span></button>')
  }
  Add-Line '    </div>'
  ViewClose
} else {
  "note: no video manifest yet - run tools\build-videos.ps1 first (videography view skipped)"
}

$block = $sb.ToString().TrimEnd()

$path = Join-Path $Project "photography.html"
$t = ([System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)) -replace "`r`n", "`n"

$a = $t.IndexOf('<!-- VIEWS:START')
$b = $t.IndexOf('<!-- VIEWS:END -->')
if ($a -lt 0 -or $b -lt 0 -or $b -le $a) { "ABORT: VIEWS markers not found (a=$a b=$b)"; exit 1 }
$a = $t.IndexOf("-->", $a) + 3

[System.IO.File]::WriteAllText($path, ($t.Substring(0, $a) + "`n`n" + $block + "`n`n" + $t.Substring($b)),
  (New-Object System.Text.UTF8Encoding($false)))

"views written: street $(($rows|Where-Object{$_.division -eq 'street'}).Count), landscapes $($land.Count), motorsports $($stills.Count + $rollers.Count) ($($sets.Count) stills sets), personal 0"
