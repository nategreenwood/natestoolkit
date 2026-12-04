# Draws the Nate's Toolkit project logo (512x512 PNG) used as the CurseForge avatar.
# A beam of light inside a golden proc-style ring, bolted together with rivets and iron clamps, on a deep blue background.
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

# Hardware: the ring is bolted together like armour. Domed rivets around it, and four iron clamps across it.
function P($x, $y) { New-Object System.Drawing.PointF ([single]$x), ([single]$y) }
function Rivet($x, $y, $r, $metal) {
    $g.FillEllipse((New-Object System.Drawing.SolidBrush (Color 170 0 0 0)), $x - $r + 1, $y - $r + 2, $r * 2, $r * 2)
    if ($metal -eq 'gold') { $hi = Color 255 255 245 190; $lo = Color 255 130 80 15 }
    else { $hi = Color 255 245 247 252; $lo = Color 255 70 74 86 }
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush (P ($x - $r) ($y - $r)), (P ($x + $r) ($y + $r)), $hi, $lo
    $g.FillEllipse($br, $x - $r, $y - $r, $r * 2, $r * 2)
    $g.DrawEllipse((New-Object System.Drawing.Pen (Color 255 30 30 36), 1.5), $x - $r, $y - $r, $r * 2, $r * 2)
    $g.FillEllipse((New-Object System.Drawing.SolidBrush (Color 230 255 255 255)), $x - $r * 0.55, $y - $r * 0.62, $r * 0.6, $r * 0.48)
}
function IronPlate($x, $y, $w, $h) {
    $g.FillRectangle((New-Object System.Drawing.Drawing2D.LinearGradientBrush (P 0 $y), (P 0 ($y + $h)), (Color 255 200 206 218), (Color 255 62 66 78)), $x, $y, $w, $h)
    $g.DrawRectangle((New-Object System.Drawing.Pen (Color 255 25 25 32), 3), $x, $y, $w, $h)
    $g.DrawLine((New-Object System.Drawing.Pen (Color 150 255 255 255), 2), $x + 3, $y + 3, $x + $w - 3, $y + 3)
}
# gold rivets along the ring, skipping where the clamps sit
for ($a = 0; $a -lt 360; $a += 22.5) {
    if (($a - 45) % 90 -eq 0) { continue }
    $t = $a * [Math]::PI / 180
    Rivet ($c + $ringR * [Math]::Cos($t)) ($c + $ringR * [Math]::Sin($t)) 5.5 'gold'
}
# iron clamps on the diagonals, each with two rivets, lying across the ring
foreach ($a in @(45, 135, 225, 315)) {
    $state = $g.Save()
    $g.TranslateTransform($c, $c)
    $g.RotateTransform($a)
    IronPlate ($ringR - 28) (-13) 56 26
    Rivet ($ringR - 15) 0 5.5 'iron'
    Rivet ($ringR + 15) 0 5.5 'iron'
    $g.Restore($state)
}
# a riveted iron mount for the lens at the foot of the beam
$mount = New-Object System.Drawing.Drawing2D.GraphicsPath
$mount.AddPolygon([System.Drawing.PointF[]]@((P ($c - 70) ($c + 138)), (P ($c + 70) ($c + 138)), (P ($c + 52) ($c + 160)), (P ($c - 52) ($c + 160))))
$g.FillPath((New-Object System.Drawing.Drawing2D.LinearGradientBrush (P 0 ($c + 138)), (P 0 ($c + 160)), (Color 255 200 206 218), (Color 255 62 66 78)), $mount)
$g.DrawPath((New-Object System.Drawing.Pen (Color 255 25 25 32), 3), $mount)
foreach ($x in @(($c - 50), ($c - 17), ($c + 17), ($c + 50))) { Rivet $x ($c + 149) 5 'iron' }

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
