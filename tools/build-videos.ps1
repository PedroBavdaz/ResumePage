param(
  [Parameter(Mandatory = $true)][string]$Source,   # folder of full-quality edits
  [string]$Project = ".",
  [int]$LongEdge = 1280,                           # cap on the longer side
  [int]$Crf = 26,                                  # these are the content, not decor
  [string]$AudioBitrate = "128k",
  [string]$RotateList = "",                        # default: tools\rotate.txt
  [string[]]$Only = @()                            # re-do just these (name fragments)
)

# Transcodes every video in a folder into web-sized MP4s plus a poster each,
# and writes assets/video/work/manifest.json for build-photography.ps1.
#
# Unlike the background reel, these films are the thing people came to watch,
# so the audio is KEPT and the quality target is higher. Nothing is fetched
# until a visitor clicks a film, so the page cost is the posters alone.
#
#   powershell -ExecutionPolicy Bypass -File tools\build-videos.ps1 `
#       -Source "C:\path\to\ALLEDITS" -Project .

$ErrorActionPreference = "Stop"

function Need($exe) {
  $c = Get-Command $exe -ErrorAction SilentlyContinue
  if (-not $c) { throw "$exe is not on PATH. Install FFmpeg, then reopen the terminal." }
}
Need ffmpeg; Need ffprobe

if (-not (Test-Path -LiteralPath $Source)) { throw "Source folder not found: $Source" }

$outDir  = Join-Path $Project "assets\video\work"
$postDir = Join-Path $outDir "poster"
foreach ($d in @($outDir, $postDir)) {
  if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

# A filename like 6e1b7639bf64417a9cf935c15fabad44 carries no title, so those
# get numbered placeholders. Rename the source file and re-run to fix one.
function Title($name) {
  $base = [System.IO.Path]::GetFileNameWithoutExtension($name)
  if ($base -match '^(copy_)?[0-9a-fA-F]{8}[-0-9a-fA-F]{20,}$') { return $null }
  $t = $base -replace '[_-]+', ' '
  $t = ($t -creplace '(?<=[a-z])(?=[A-Z])', ' ').Trim()
  return (Get-Culture).TextInfo.ToTitleCase($t.ToLower())
}
function Slug($name) {
  $s = [System.IO.Path]::GetFileNameWithoutExtension($name).ToLower()
  $s = $s -replace '[^a-z0-9]+', '-'
  return $s.Trim('-')
}

# --- rotation ---------------------------------------------------------------
# Some clips are shot sideways: stored 1080x1920, but the content and any
# burnt-in titles run across the long edge. There is no rotation flag in the
# file to read, so the turn has to be declared. tools\rotate.txt holds one
# "filename-fragment direction" per line (ccw / cw / 180); '#' comments.
if (-not $RotateList) { $RotateList = Join-Path $PSScriptRoot "rotate.txt" }
$rotRules = @()
if (Test-Path -LiteralPath $RotateList) {
  foreach ($line in Get-Content -LiteralPath $RotateList) {
    $s = $line.Trim()
    if (-not $s -or $s.StartsWith("#")) { continue }
    $parts = $s -split '\s+', 2
    $rotRules += [pscustomobject]@{
      Match = $parts[0]
      Dir   = if ($parts.Count -gt 1) { $parts[1].Trim().ToLower() } else { "ccw" }
    }
  }
}
function RotationFor($name) {
  foreach ($r in $rotRules) { if ($name -like "*$($r.Match)*") { return $r.Dir } }
  return $null
}

$files = Get-ChildItem -LiteralPath $Source -File |
         Where-Object { $_.Extension -match '^\.(mp4|mov|m4v|avi|mkv)$' } |
         Sort-Object Name
if (-not $files) { throw "No video files in $Source" }

# With -Only, the films not named keep the rows they already have, so a
# partial re-encode never drops the rest out of the manifest.
$prev = @{}
$manPath = Join-Path $outDir "manifest.json"
if ($Only.Count -and (Test-Path -LiteralPath $manPath)) {
  foreach ($r in (Get-Content $manPath -Raw | ConvertFrom-Json | ForEach-Object { $_ })) {
    $prev[$r.slug] = $r
  }
}
function Selected($name) {
  if (-not $Only.Count) { return $true }
  foreach ($o in $Only) { if ($name -like "*$o*") { return $true } }
  return $false
}

$rows = @()
$untitled = 0
$n = 0
foreach ($f in $files) {
  $n++

  if (-not (Selected $f.Name)) {
    $keep = $prev[(Slug $f.Name)]
    if ($keep) {
      Write-Host ("[{0}/{1}] {2}  (kept)" -f $n, $files.Count, $f.Name)
      if ($keep.title -match '^Untitled \d+$') { $untitled++ }
      $rows += $keep
      continue
    }
  }
  $j = ffprobe -v error -select_streams v:0 -show_entries stream=width,height `
       -show_entries format=duration -of json -- $f.FullName | ConvertFrom-Json
  $iw = [int]$j.streams[0].width
  $ih = [int]$j.streams[0].height
  $dur = [double]$j.format.duration

  # a quarter turn swaps the frame before anything is scaled
  $rot = RotationFor $f.Name
  $vf = @()
  switch ($rot) {
    "ccw" { $vf += "transpose=2"; $t = $iw; $iw = $ih; $ih = $t }
    "cw"  { $vf += "transpose=1"; $t = $iw; $iw = $ih; $ih = $t }
    "180" { $vf += "transpose=1,transpose=1" }
    $null { }
    default { throw "rotate.txt: unknown direction '$rot' for $($f.Name)" }
  }

  # cap the LONG edge, whichever way the film is shot - some of these are
  # portrait, and a blanket "1280 wide" would blow those up, not shrink them
  $scale = if ($iw -ge $ih) { [Math]::Min($LongEdge, $iw) / $iw } else { [Math]::Min($LongEdge, $ih) / $ih }
  if ($scale -gt 1) { $scale = 1 }
  $w = [int][Math]::Round($iw * $scale / 2) * 2
  $h = [int][Math]::Round($ih * $scale / 2) * 2

  $slug = Slug $f.Name
  $mp4  = Join-Path $outDir  "$slug.mp4"
  $post = Join-Path $postDir "$slug.jpg"

  $vf += "scale=$w`:$h"
  $chain = $vf -join ","

  $tag = if ($rot) { " [rotated $rot]" } else { "" }
  Write-Host ("[{0}/{1}] {2}  ->  {3}x{4}{5}" -f $n, $files.Count, $f.Name, $w, $h, $tag)

  ffmpeg -hide_banner -loglevel error -y -i $f.FullName `
    -vf $chain -c:v libx264 -profile:v high -pix_fmt yuv420p `
    -crf $Crf -preset medium `
    -c:a aac -b:a $AudioBitrate -ac 2 `
    -movflags +faststart -- $mp4
  if ($LASTEXITCODE -ne 0) { throw "encode failed: $($f.Name)" }

  # poster a little way in, so it is not a black first frame.
  # -ss AFTER -i is frame-accurate; before it snaps to a keyframe.
  $at = [Math]::Min(1.5, [Math]::Max(0.0, $dur - 0.3))
  ffmpeg -hide_banner -loglevel error -y -i $f.FullName -ss $at `
    -vf $chain -frames:v 1 -q:v 5 -- $post
  if ($LASTEXITCODE -ne 0) { throw "poster failed: $($f.Name)" }

  $title = Title $f.Name
  if (-not $title) { $untitled++; $title = "Untitled $untitled" }

  $rows += [pscustomobject]@{
    slug = $slug; title = $title; file = "$slug.mp4"; poster = "$slug.jpg"
    w = $w; h = $h; seconds = [math]::Round($dur, 1)
    mb = [math]::Round((Get-Item -LiteralPath $mp4).Length / 1MB, 2)
  }
}

$rows | ConvertTo-Json -Depth 4 |
  Set-Content (Join-Path $outDir "manifest.json") -Encoding utf8

""
$rows | Select-Object title, @{n='dim';e={"$($_.w)x$($_.h)"}}, seconds, mb | Format-Table -AutoSize
"{0} films, {1:N1} MB of video, {2:N1} MB of posters." -f $rows.Count,
  ($rows | Measure-Object mb -Sum).Sum,
  ((Get-ChildItem $postDir -File | Measure-Object Length -Sum).Sum / 1MB)
if ($untitled) { "`n$untitled file(s) had no usable name -> 'Untitled N'. Rename the source and re-run." }
