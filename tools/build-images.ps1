param([string]$Raw, [string]$Project)

Add-Type -AssemblyName System.Drawing

$jpeg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() |
        Where-Object { $_.MimeType -eq 'image/jpeg' }

function Save-Jpeg($bmp, $path, $quality) {
  $ps = New-Object System.Drawing.Imaging.EncoderParameters(1)
  $ps.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter(
                   [System.Drawing.Imaging.Encoder]::Quality, [int64]$quality)
  $bmp.Save($path, $jpeg, $ps)
  $ps.Dispose()
}

# EXIF orientation (tag 274). A new Bitmap carries no property items, so the
# re-encode also drops EXIF and GPS - which is exactly what we want before
# these go into a public repo.
function Get-Orientation($img) {
  try { if ($img.PropertyIdList -contains 274) { return $img.GetPropertyItem(274).Value[0] } } catch {}
  return 1
}

function Resize-One($img, $longEdge) {
  $w = $img.Width; $h = $img.Height
  $scale = $longEdge / [Math]::Max($w, $h)
  if ($scale -gt 1) { $scale = 1 }                 # never upscale
  $nw = [int][Math]::Round($w * $scale)
  $nh = [int][Math]::Round($h * $scale)
  $bmp = New-Object System.Drawing.Bitmap($nw, $nh)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode  = 'HighQualityBicubic'
  $g.PixelOffsetMode    = 'HighQuality'
  $g.SmoothingMode      = 'HighQuality'
  $g.CompositingQuality = 'HighQuality'
  $g.DrawImage($img, 0, 0, $nw, $nh)
  $g.Dispose()
  return $bmp
}

$jobs = @()
foreach ($d in Get-ChildItem -Path $Raw -Directory | Sort-Object Name) {
  $n = $d.Name
  if ($n -eq 'Rollers') {
    $jobs += [pscustomobject]@{ Dir=$d.FullName; Division='motorsports'; Album='rollers'
      Title='Rollers'; Slug='rollers'; Out='gallery\motorsports\rollers' }
  } elseif ($n -eq 'Steet' -or $n -eq 'Street') {
    $jobs += [pscustomobject]@{ Dir=$d.FullName; Division='street'; Album=''
      Title='Street'; Slug='street'; Out='gallery\street' }
  } elseif ($n -eq 'Landscapes') {
    $jobs += [pscustomobject]@{ Dir=$d.FullName; Division='landscapes'; Album=''
      Title='Landscapes'; Slug='landscape'; Out='gallery\landscapes' }
  } elseif ($n -like 'Stills-*') {
    $t = $n.Substring(7)
    $s = $t.ToLower()
    $jobs += [pscustomobject]@{ Dir=$d.FullName; Division='motorsports'; Album='stills'
      Title=$t; Slug=$s; Out="gallery\motorsports\stills\$s" }
  }
}

$rows = @()
foreach ($j in $jobs) {
  $thumbDir = Join-Path $Project "assets\img\$($j.Out)\thumb"
  $fullDir  = Join-Path $Project "assets\img\$($j.Out)\full"
  New-Item -ItemType Directory -Force -Path $thumbDir, $fullDir | Out-Null

  $files = Get-ChildItem -Path $j.Dir -Recurse -File |
           Where-Object { $_.Extension -match '^\.(jpg|jpeg|png|webp|tif|tiff)$' } |
           Sort-Object { [regex]::Replace($_.Name, '\d+', { param($m) $m.Value.PadLeft(6,'0') }) }
  $i = 0
  foreach ($f in $files) {
    $i++
    $name = "{0}-{1:d2}.jpg" -f $j.Slug, $i

    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
    $ms = New-Object System.IO.MemoryStream(,$bytes)
    try { $img = [System.Drawing.Image]::FromStream($ms) }
    catch { "SKIP (unreadable): $($f.FullName)"; $ms.Dispose(); continue }

    switch (Get-Orientation $img) {
      3 { $img.RotateFlip('Rotate180FlipNone') }
      6 { $img.RotateFlip('Rotate90FlipNone') }
      8 { $img.RotateFlip('Rotate270FlipNone') }
    }

    $full = Resize-One $img 2000
    Save-Jpeg $full (Join-Path $fullDir $name) 72
    $w = $full.Width; $h = $full.Height
    $full.Dispose()

    $thumb = Resize-One $img 800
    Save-Jpeg $thumb (Join-Path $thumbDir $name) 70
    $thumb.Dispose()

    $img.Dispose(); $ms.Dispose()

    $rows += [pscustomobject]@{
      division = $j.Division; album = $j.Album; albumTitle = $j.Title
      slug = $j.Slug; file = $name; w = $w; h = $h
      path = ($j.Out -replace '\\','/')
    }
  }
  "done  $($j.Title.PadRight(12)) $i images"
}

$rows | ConvertTo-Json -Depth 3 |
  Set-Content -Encoding utf8 (Join-Path $Project "assets\img\manifest.json")
"`nTOTAL $($rows.Count) images"
