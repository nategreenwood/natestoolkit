# Draws the Nate's Toolkit project logo (512x512 PNG) used as the CurseForge avatar.
# A beam of light inside a silver octagon frame edged in brown, bolted together with bronze clamps and rivets, on a deep blue background.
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

# Silver octagon frame with a dark brown edge, no glow. $ringR is the distance to the middle of each side.
$ringR = 178
$corner = $ringR / [Math]::Cos([Math]::PI / 8)
$frame = New-Object System.Drawing.Drawing2D.GraphicsPath
$frame.AddPolygon([System.Drawing.PointF[]]@(0..7 | ForEach-Object {
    $t = (22.5 + 45 * $_) * [Math]::PI / 180
    New-Object System.Drawing.PointF ([single]($c + $corner * [Math]::Cos($t))), ([single]($c + $corner * [Math]::Sin($t)))
}))
foreach ($layer in @(@(62, 40, 22, 30), @(172, 178, 190, 16), @(238, 242, 248, 4))) {
    $pen = New-Object System.Drawing.Pen (Color 255 $layer[0] $layer[1] $layer[2]), $layer[3]
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Miter
    $g.DrawPath($pen, $frame); $pen.Dispose()
}

# Hardware: the frame is bolted together like armour. Bronze rivets on its corners and sides, four bronze clamps with iron rivets across it.
function P($x, $y) { New-Object System.Drawing.PointF ([single]$x), ([single]$y) }
function Rivet($x, $y, $r, $metal) {
    $g.FillEllipse((New-Object System.Drawing.SolidBrush (Color 170 0 0 0)), $x - $r + 1, $y - $r + 2, $r * 2, $r * 2)
    if ($metal -eq 'bronze') { $hi = Color 255 232 200 160; $lo = Color 255 85 52 24 }
    else { $hi = Color 255 245 247 252; $lo = Color 255 70 74 86 }
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush (P ($x - $r) ($y - $r)), (P ($x + $r) ($y + $r)), $hi, $lo
    $g.FillEllipse($br, $x - $r, $y - $r, $r * 2, $r * 2)
    $g.DrawEllipse((New-Object System.Drawing.Pen (Color 255 30 30 36), 1.5), $x - $r, $y - $r, $r * 2, $r * 2)
    $g.FillEllipse((New-Object System.Drawing.SolidBrush (Color 230 255 255 255)), $x - $r * 0.55, $y - $r * 0.62, $r * 0.6, $r * 0.48)
}
function BronzePlate($x, $y, $w, $h) {
    $g.FillRectangle((New-Object System.Drawing.Drawing2D.LinearGradientBrush (P 0 $y), (P 0 ($y + $h)), (Color 255 176 124 80), (Color 255 82 50 25)), $x, $y, $w, $h)
    $g.DrawRectangle((New-Object System.Drawing.Pen (Color 255 25 25 32), 3), $x, $y, $w, $h)
    $g.DrawLine((New-Object System.Drawing.Pen (Color 150 255 255 255), 2), $x + 3, $y + 3, $x + $w - 3, $y + 3)
}
# bronze rivets on every corner and in the middle of the straight sides (the diagonal sides get clamps)
for ($a = 0; $a -lt 360; $a += 22.5) {
    if (($a - 45) % 90 -eq 0) { continue }
    $t = $a * [Math]::PI / 180
    $rr = if ($a % 45 -eq 0) { $ringR } else { $corner }
    Rivet ($c + $rr * [Math]::Cos($t)) ($c + $rr * [Math]::Sin($t)) 6 'bronze'
}
# bronze clamps across the middle of the diagonal sides, each with two rivets
foreach ($a in @(45, 135, 225, 315)) {
    $state = $g.Save()
    $g.TranslateTransform($c, $c)
    $g.RotateTransform($a)
    BronzePlate ($ringR - 28) (-13) 56 26
    Rivet ($ringR - 15) 0 5.5 'iron'
    Rivet ($ringR + 15) 0 5.5 'iron'
    $g.Restore($state)
}
# a riveted bronze mount for the lens at the foot of the beam
$mount = New-Object System.Drawing.Drawing2D.GraphicsPath
$mount.AddPolygon([System.Drawing.PointF[]]@((P ($c - 70) ($c + 138)), (P ($c + 70) ($c + 138)), (P ($c + 52) ($c + 160)), (P ($c - 52) ($c + 160))))
$g.FillPath((New-Object System.Drawing.Drawing2D.LinearGradientBrush (P 0 ($c + 138)), (P 0 ($c + 160)), (Color 255 176 124 80), (Color 255 82 50 25)), $mount)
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
$g.FillPath((New-Object System.Drawing.SolidBrush (Color 255 240 244 250)), $star)

$g.Dispose()
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
