# Draws the Nate's Toolkit project logo (512x512 PNG) used as the CurseForge avatar.
# A beam of light inside a golden proc-style ring, on a deep blue background.
Add-Type -AssemblyName System.Drawing

$size = 512
$out = Join-Path $PSScriptRoot 'logo.png'
$bmp = New-Object System.Drawing.Bitmap $size, $size
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$c = $size / 2

function Color($a, $r, $gr, $b) { [System.Drawing.Color]::FromArgb($a, $r, $gr, $b) }

# Background: radial navy glow
$bgPath = New-Object System.Drawing.Drawing2D.GraphicsPath
$bgPath.AddEllipse(-120, -120, $size + 240, $size + 240)
$bg = New-Object System.Drawing.Drawing2D.PathGradientBrush $bgPath
$bg.CenterColor = Color 255 28 52 92
$bg.SurroundColors = @(Color 255 6 10 22)
$g.FillRectangle($bg, 0, 0, $size, $size)

# Soft golden halo behind the ring
for ($i = 0; $i -lt 18; $i++) {
    $r = 200 - $i * 3
    $pen = New-Object System.Drawing.Pen (Color (8 + $i) 255 190 60), 26
    $g.DrawEllipse($pen, $c - $r, $c - $r, $r * 2, $r * 2)
    $pen.Dispose()
}

# Golden ring (proc-glow style): dark core with bright edges
$ringR = 178
$pen = New-Object System.Drawing.Pen (Color 255 120 70 10), 30
$g.DrawEllipse($pen, $c - $ringR, $c - $ringR, $ringR * 2, $ringR * 2); $pen.Dispose()
$pen = New-Object System.Drawing.Pen (Color 255 255 200 70), 16
$g.DrawEllipse($pen, $c - $ringR, $c - $ringR, $ringR * 2, $ringR * 2); $pen.Dispose()
$pen = New-Object System.Drawing.Pen (Color 255 255 245 200), 4
$g.DrawEllipse($pen, $c - $ringR, $c - $ringR, $ringR * 2, $ringR * 2); $pen.Dispose()

# Beam: a tall tapered shaft of light, white core fading to blue
$beam = New-Object System.Drawing.Drawing2D.GraphicsPath
$beam.AddPolygon([System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF ($c - 46), ($c + 150)),
    (New-Object System.Drawing.PointF ($c - 12), ($c - 150)),
    (New-Object System.Drawing.PointF ($c + 12), ($c - 150)),
    (New-Object System.Drawing.PointF ($c + 46), ($c + 150))
))
$beamBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Object System.Drawing.PointF $c, ($c - 150)), (New-Object System.Drawing.PointF $c, ($c + 150)), (Color 255 255 255 255), (Color 120 64 192 255)
$g.FillPath($beamBrush, $beam)
$core = New-Object System.Drawing.Drawing2D.GraphicsPath
$core.AddPolygon([System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF ($c - 14), ($c + 150)),
    (New-Object System.Drawing.PointF ($c - 3), ($c - 150)),
    (New-Object System.Drawing.PointF ($c + 3), ($c - 150)),
    (New-Object System.Drawing.PointF ($c + 14), ($c + 150))
))
$g.FillPath((New-Object System.Drawing.SolidBrush (Color 230 255 255 255)), $core)

# Base: a small glowing lens the beam rises from
for ($i = 0; $i -lt 10; $i++) {
    $w = 150 - $i * 10; $h = 44 - $i * 3
    $g.FillEllipse((New-Object System.Drawing.SolidBrush (Color (20 + $i * 10) 120 210 255)), $c - $w / 2, $c + 150 - $h / 2, $w, $h)
}

# Spark at the top of the beam (four-point star)
$star = New-Object System.Drawing.Drawing2D.GraphicsPath
$sy = $c - 150
$star.AddPolygon([System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF $c, ($sy - 46)),
    (New-Object System.Drawing.PointF ($c + 10), ($sy - 10)),
    (New-Object System.Drawing.PointF ($c + 46), $sy),
    (New-Object System.Drawing.PointF ($c + 10), ($sy + 10)),
    (New-Object System.Drawing.PointF $c, ($sy + 46)),
    (New-Object System.Drawing.PointF ($c - 10), ($sy + 10)),
    (New-Object System.Drawing.PointF ($c - 46), $sy),
    (New-Object System.Drawing.PointF ($c - 10), ($sy - 10))
))
for ($i = 0; $i -lt 8; $i++) {
    $r = 40 - $i * 4
    $g.FillEllipse((New-Object System.Drawing.SolidBrush (Color (14 + $i * 6) 255 230 140)), $c - $r, $sy - $r, $r * 2, $r * 2)
}
$g.FillPath((New-Object System.Drawing.SolidBrush (Color 255 255 250 220)), $star)

$g.Dispose()
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
