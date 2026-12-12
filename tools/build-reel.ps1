param(
  [Parameter(Mandatory = $true)][string]$Source,   # the original edit, full quality
  [string]$Project = ".",
  [double]$Start = 0,                              # seconds into the source
  [double]$Duration = 0,                           # 0 = to the end
  [int]$Width = 1920,                              # desktop pair
  [int]$SmallWidth = 1280,                         # phone / tablet pair
  [int]$Crf = 32,                                  # H.264: higher = smaller
  [int]$VpxCrf = 44,                               # VP9: higher = smaller
  [double]$PosterAt = 17                           # seconds; pick a good frame
)

# Builds the photography page's background reel from a full-quality export:
# two silent MP4s (one for desktop, a lighter one for phones) and
# a poster frame - then points photography.html at all of them.
#
# Why two: the reel plays on phones too, and a phone has no use for a
# 1080p file it will scale into a 375px column. The small one is a
# fraction of the size for the same apparent quality on that screen.
#
#   powershell -ExecutionPolicy Bypass -File tools\build-reel.ps1 `
#       -Source "C:\path\to\edit.mp4" -Project .

$ErrorActionPreference = "Stop"

function Need($exe) {
  $c = Get-Command $exe -ErrorAction SilentlyContinue
  if (-not $c) { throw "$exe is not on PATH. Install FFmpeg, then reopen the terminal." }
  return $c.Source
}
$ffmpeg  = Need ffmpeg
$ffprobe = Need ffprobe

if (-not (Test-Path -LiteralPath $Source)) { throw "Source not found: $Source" }

$outDir    = Join-Path $Project "assets\video"
$posterDir = Join-Path $Project "assets\img\bg"
foreach ($d in @($outDir, $posterDir)) {
  if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d | Out-Null }
}

# ---------------------------------------------------------------- probe ----
$probe = & $ffprobe -v error -select_streams v:0 `
  -show_entries stream=width,height -show_entries format=duration `
  -of json -- $Source | ConvertFrom-Json
$sw  = [int]$probe.streams[0].width
$sh  = [int]$probe.streams[0].height
$dur = [double]$probe.format.duration
"source: {0}x{1}, {2:N1}s, {3:N1} MB" -f $sw, $sh, $dur, ((Get-Item -LiteralPath $Source).Length / 1MB)

$trim = @()
if ($Start -gt 0)    { $trim += @("-ss", $Start) }
if ($Duration -gt 0) { $trim += @("-t",  $Duration) }

# -an everywhere: the <video> is muted, so a sound track is weight no one
# can hear. This source carried a lossless FLAC track - most of its bulk.
function Encode($w, $suffix) {
  if ($w -gt $sw) { $w = $sw }          # never upscale
  $scale = "scale=$w`:-2"               # -2 keeps height even, required by both
  $mp4  = Join-Path $outDir "reel$suffix.mp4"

  Write-Host "encoding reel$suffix.mp4 (${w}w)..."
  & $ffmpeg -hide_banner -loglevel error -y @trim -i $Source `
    -vf $scale -c:v libx264 -profile:v high -pix_fmt yuv420p `
    -crf $Crf -preset slow -an -movflags +faststart -- $mp4
  if ($LASTEXITCODE -ne 0) { throw "mp4 encode failed ($suffix)" }


  return $mp4
}

$big   = Encode $Width      ""
$small = Encode $SmallWidth "-sm"

# ---------------------------------------------------------------- poster ----
# Shown before the video decodes, and it IS the page for anyone on reduced
# motion or save-data. Chosen by hand (-PosterAt), not grabbed from the first
# second: pick a wide frame with nothing important in the bottom left, where
# the section plates sit. To audit the options:
#   ffmpeg -i SRC -vf "fps=1/2,scale=320:-2,tile=5x3" -frames:v 1 sheet.png
$post = Join-Path $posterDir "reel-poster.jpg"
$at = [Math]::Min($PosterAt, [Math]::Max(0.0, $dur - 0.5))
# -ss AFTER -i: slower, but frame-accurate. Seeking before the input lands on
# the nearest keyframe, which is how you end up with a different shot.
& $ffmpeg -hide_banner -loglevel error -y -i $Source -ss $at `
  -vf "scale=$Width`:-2" -frames:v 1 -q:v 4 -- $post
if ($LASTEXITCODE -ne 0) { throw "poster extract failed" }

# ------------------------------------------------------------ wire it up ----
$page = Join-Path $Project "photography.html"
$t = ([System.IO.File]::ReadAllText($page, [System.Text.Encoding]::UTF8)) -replace "`r`n", "`n"
$before = $t
$t = [regex]::Replace($t, 'data-mp4-sm="[^"]*"',  'data-mp4-sm="assets/video/reel-sm.mp4"')
$t = [regex]::Replace($t, 'data-mp4="[^"]*"',     'data-mp4="assets/video/reel.mp4"')
$t = [regex]::Replace($t, '(<video class="reel__v"[\s\S]{0,300}?poster=")[^"]*(")',
                      '${1}assets/img/bg/reel-poster.jpg${2}')
if ($t -eq $before) { "note: photography.html already pointed at these files" }
[System.IO.File]::WriteAllText($page, $t, (New-Object System.Text.UTF8Encoding($false)))

# ----------------------------------------------------------------- report ----
""
foreach ($f in @($big, $small, $post)) {
  "{0,-20} {1,8:N2} MB" -f (Split-Path $f -Leaf), ((Get-Item -LiteralPath $f).Length / 1MB)
}
$desktop = (Get-Item $big).Length / 1MB
$phone   = (Get-Item $small).Length / 1MB
""
"a visitor downloads ONE file: {0:N1} MB on desktop, {1:N1} MB on a phone." -f $desktop, $phone
if ($phone -gt 3) { "NOTE: heavy for a phone. Try -Duration 15, or raise -Crf / -VpxCrf." }
