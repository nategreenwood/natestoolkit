# Draws the Nate's Toolkit project logo (512x512 PNG) used as the CurseForge avatar.
# A wooden toolbox with steel fittings, a wrench and a hammer behind it, inside a brushed-steel octagon edged in
# brown and bolted with bronze clamps, on a dark slate background. Shaded as real materials (brushed metal, wood
# grain, soft shadows from one light at the top left), with thin edges rather than outlines.
Add-Type -AssemblyName System.Drawing

$size = 512
$c = $size / 2
$out = Join-Path $PSScriptRoot 'logo.png'
$bmp = New-Object System.Drawing.Bitmap $size, $size
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$rnd = New-Object System.Random 11

function Color($a, $r, $gr, $b) { [System.Drawing.Color]::FromArgb($a, $r, $gr, $b) }
function P($x, $y) { New-Object System.Drawing.PointF ([single]$x), ([single]$y) }
function Brush($a, $r, $gr, $b) { New-Object System.Drawing.SolidBrush (Color $a $r $gr $b) }
function Pen($a, $r, $gr, $b, $w) {
    $p = New-Object System.Drawing.Pen (Color $a $r $gr $b), $w
    $p.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Miter
    $p
}
function Poly($pts) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddPolygon([System.Drawing.PointF[]]$pts)
    $path
}
# Linear gradient through several colours ($cols: array of @(r,g,b)) at $pos (0..1).
function Lin($p1, $p2, $cols, $pos) {
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush $p1, $p2, (Color 255 0 0 0), (Color 255 0 0 0)
    $blend = New-Object System.Drawing.Drawing2D.ColorBlend $cols.Count
    $blend.Colors = [System.Drawing.Color[]]@($cols | ForEach-Object { Color 255 $_[0] $_[1] $_[2] })
    $blend.Positions = [single[]]$pos
    $br.InterpolationColors = $blend
    $br
}
$steelCols = @(@(122, 126, 134), @(224, 227, 233), @(168, 172, 180), @(196, 199, 206), @(92, 95, 103))
$steelPos = @(0, 0.3, 0.55, 0.72, 1)
function Steel($p1, $p2) { Lin $p1 $p2 $steelCols $steelPos }
function Bronze($p1, $p2) { Lin $p1 $p2 @(@(184, 136, 90), @(132, 90, 52), @(156, 110, 68), @(84, 54, 28)) @(0, 0.4, 0.65, 1) }
function Edge($w) { Pen 210 22 18 16 $w }
# Soft shadow of $path, cast down and to the right.
function Shadow($path, $dx, $dy) {
    $s = $path.Clone()
    $m = New-Object System.Drawing.Drawing2D.Matrix
    $m.Translate($dx, $dy)
    $s.Transform($m)
    for ($i = 5; $i -ge 1; $i--) { $g.DrawPath((Pen 12 0 0 0 ($i * 3)), $s) }
    $g.FillPath((Brush 95 0 0 0), $s)
}
# A shape in a material: shadow, fill, thin edge, a highlight along its top.
function Part($path, $fill, $shadow = 6) {
    if ($shadow) { Shadow $path ($shadow * 0.7) $shadow }
    $g.FillPath($fill, $path)
    $g.DrawPath((Edge 1.5), $path)
}
function Octagon($apothem) {
    $r = $apothem / [Math]::Cos([Math]::PI / 8)
    Poly @(0..7 | ForEach-Object {
        $t = (22.5 + 45 * $_) * [Math]::PI / 180
        P ($c + $r * [Math]::Cos($t)) ($c + $r * [Math]::Sin($t))
    })
}
function Rivet($x, $y, $r, $metal) {
    $g.FillEllipse((Brush 110 0 0 0), $x - $r + 1.5, $y - $r + 2.5, $r * 2, $r * 2)
    $dome = New-Object System.Drawing.Drawing2D.GraphicsPath
    $dome.AddEllipse([single]($x - $r), [single]($y - $r), [single]($r * 2), [single]($r * 2))
    $br = New-Object System.Drawing.Drawing2D.PathGradientBrush $dome
    $br.CenterPoint = P ($x - $r * 0.35) ($y - $r * 0.4)
    if ($metal -eq 'bronze') { $br.CenterColor = Color 255 214 170 120; $br.SurroundColors = @(Color 255 70 44 22) }
    else { $br.CenterColor = Color 255 228 230 235; $br.SurroundColors = @(Color 255 60 62 70) }
    $g.FillPath($br, $dome)
    $g.DrawPath((Pen 200 25 20 18 1), $dome)
}

# --- Background: dark slate, fine grain, vignette ---
$bgPath = New-Object System.Drawing.Drawing2D.GraphicsPath
$bgPath.AddEllipse(-120, -120, $size + 240, $size + 240)
$bg = New-Object System.Drawing.Drawing2D.PathGradientBrush $bgPath
$bg.CenterColor = Color 255 36 46 64
$bg.SurroundColors = @(Color 255 9 11 17)
$g.FillRectangle($bg, 0, 0, $size, $size)
for ($i = 0; $i -lt 9000; $i++) {
    $v = if ($rnd.Next(2)) { 255 } else { 0 }
    $g.FillRectangle((Brush (4 + $rnd.Next(9)) $v $v $v), $rnd.Next($size), $rnd.Next($size), 1, 1)
}

# --- Frame: brushed-steel octagon with brown edges ---
$ringR = 178; $half = 15
$band = New-Object System.Drawing.Drawing2D.GraphicsPath
$band.AddPath((Octagon ($ringR + $half)), $false)
$band.AddPath((Octagon ($ringR - $half)), $false)
Shadow $band 4 6
$g.FillPath((Lin (P ($c - 200) ($c - 200)) (P ($c + 200) ($c + 200)) @(@(222, 225, 231), @(150, 154, 163), @(200, 203, 210), @(118, 121, 130), @(170, 173, 181), @(84, 86, 94)) @(0, 0.28, 0.45, 0.62, 0.8, 1)), $band)
$state = $g.Save()
$g.SetClip($band)
for ($k = 0; $k -lt 40; $k++) {
    $v = if ($rnd.Next(2)) { 255 } else { 0 }
    $g.DrawPath((Pen (8 + $rnd.Next(18)) $v $v $v 0.8), (Octagon ($ringR - $half + $k * 0.75)))
}
$g.Restore($state)
$g.DrawPath((Pen 110 255 255 255 1.5), (Octagon ($ringR + $half - 3)))
$g.DrawPath((Pen 100 0 0 0 1.5), (Octagon ($ringR - $half + 3)))
$g.DrawPath((Pen 255 70 45 25 4), (Octagon ($ringR + $half)))
$g.DrawPath((Pen 255 70 45 25 4), (Octagon ($ringR - $half)))
# bronze rivets on the corners and the straight sides; bronze clamps across the diagonal sides
for ($a = 0; $a -lt 360; $a += 22.5) {
    if (($a - 45) % 90 -eq 0) { continue }
    $t = $a * [Math]::PI / 180
    $rr = if ($a % 45 -eq 0) { $ringR } else { $ringR / [Math]::Cos([Math]::PI / 8) }
    Rivet ($c + $rr * [Math]::Cos($t)) ($c + $rr * [Math]::Sin($t)) 5.5 'bronze'
}
foreach ($a in @(45, 135, 225, 315)) {
    $state = $g.Save()
    $g.TranslateTransform($c, $c)
    $g.RotateTransform($a)
    $plate = Poly @((P ($ringR - 28) -13), (P ($ringR + 28) -13), (P ($ringR + 28) 13), (P ($ringR - 28) 13))
    Part $plate (Bronze (P 0 -13) (P 0 13)) 3
    $g.DrawLine((Pen 90 255 230 200 1.2), $ringR - 26, -11, $ringR + 26, -11)
    Rivet ($ringR - 15) 0 5 'iron'
    Rivet ($ringR + 15) 0 5 'iron'
    $g.Restore($state)
}

# --- Tools behind the box ---
function Along($x, $y, $angle, [scriptblock]$draw) {
    $state = $g.Save()
    $g.TranslateTransform($x, $y)
    $g.RotateTransform($angle)
    & $draw
    $g.Restore($state)
}
# wrench: forged steel, open jaw at the top left
Along ($c + 40) ($c + 60) -135 {
    $L = 175
    $wrench = Poly @((P 0 -10), (P ($L - 6) -10), (P ($L - 6) -15), (P ($L + 8) -31), (P ($L + 40) -31), (P ($L + 40) -11),
        (P ($L + 16) -11), (P ($L + 16) 11), (P ($L + 40) 11), (P ($L + 40) 31), (P ($L + 8) 31), (P ($L - 6) 15), (P ($L - 6) 10), (P 0 10))
    Part $wrench (Steel (P 0 -31) (P 0 31))
    $g.DrawLine((Pen 120 255 255 255 1.2), 4, -6, $L - 8, -6)
    $g.DrawLine((Pen 70 0 0 0 1.2), 4, 7, $L - 8, 7)
}
# hammer: hickory handle, steel sledge head
Along ($c - 40) ($c + 60) -45 {
    $L = 165
    $handle = Poly @((P 0 -9), (P $L -9), (P $L 9), (P 0 9))
    Part $handle (Lin (P 0 -9) (P 0 9) @(@(176, 128, 80), @(140, 96, 56), @(92, 60, 32)) @(0, 0.45, 1))
    foreach ($yy in @(-5, -1, 3, 6)) { $g.DrawLine((Pen (40 + $rnd.Next(40)) 70 44 22 0.8), 2, $yy, $L - 4, $yy + $rnd.Next(-1, 2)) }
    $head = Poly @((P ($L - 14) -44), (P ($L + 14) -44), (P ($L + 20) -38), (P ($L + 20) 38), (P ($L + 14) 44),
        (P ($L - 14) 44), (P ($L - 20) 38), (P ($L - 20) -38))
    Part $head (Steel (P ($L + 20) 0) (P ($L - 20) 0))
    $g.DrawLine((Pen 90 0 0 0 1.2), $L - 20, -32, $L + 20, -32)
    $g.DrawLine((Pen 90 0 0 0 1.2), $L - 20, 32, $L + 20, 32)
}

# --- Handle: a forged steel bracket ---
$bracket = Poly @((P ($c - 47) ($c - 24)), (P ($c - 47) ($c - 67)), (P ($c + 47) ($c - 67)), (P ($c + 47) ($c - 24)),
    (P ($c + 37) ($c - 24)), (P ($c + 37) ($c - 57)), (P ($c - 37) ($c - 57)), (P ($c - 37) ($c - 24)))
Part $bracket (Steel (P ($c - 47) ($c - 67)) (P ($c + 47) ($c - 24)))
$g.DrawLine((Pen 120 255 255 255 1.2), $c - 45, $c - 65, $c + 45, $c - 65)

# --- Box: oak planks, steel lid, rail and fittings ---
$body = Poly @((P ($c - 105) $c), (P ($c + 105) $c), (P ($c + 105) ($c + 100)), (P ($c - 105) ($c + 100)))
Shadow $body 8 11
$g.FillPath((Lin (P 0 $c) (P 0 ($c + 100)) @(@(134, 90, 54), @(108, 70, 40), @(78, 49, 27)) @(0, 0.5, 1)), $body)
$state = $g.Save()
$g.SetClip($body)
for ($i = 0; $i -lt 90; $i++) {
    $y0 = $c + $rnd.NextDouble() * 100
    $wob = ($rnd.NextDouble() - 0.5) * 6
    $dark = $rnd.Next(4) -gt 0
    $pen = if ($dark) { Pen (20 + $rnd.Next(55)) 52 30 14 (0.6 + $rnd.NextDouble()) } else { Pen (15 + $rnd.Next(25)) 196 146 96 0.8 }
    $g.DrawBezier($pen, (P ($c - 110) $y0), (P ($c - 40) ($y0 + $wob)), (P ($c + 30) ($y0 - $wob)), (P ($c + 110) ($y0 + $wob * 0.5)))
}
foreach ($yy in @(($c + 33), ($c + 66))) {
    $g.DrawLine((Pen 210 40 24 12 2), $c - 105, $yy, $c + 105, $yy)
    $g.DrawLine((Pen 60 210 160 110 1), $c - 105, $yy + 2, $c + 105, $yy + 2)
}
$g.FillRectangle((New-Object System.Drawing.Drawing2D.LinearGradientBrush (P 0 $c), (P 0 ($c + 16)), (Color 140 0 0 0), (Color 0 0 0 0)), $c - 105, $c, 210, 16)
$g.Restore($state)
$g.DrawPath((Edge 1.5), $body)

$lid = Poly @((P ($c - 88) ($c - 24)), (P ($c + 88) ($c - 24)), (P ($c + 112) ($c + 4)), (P ($c - 112) ($c + 4)))
Part $lid (Steel (P 0 ($c - 24)) (P 0 ($c + 4))) 3
$state = $g.Save()
$g.SetClip($lid)
for ($i = 0; $i -lt 30; $i++) {
    $yy = $c - 24 + $rnd.NextDouble() * 28; $v = if ($rnd.Next(2)) { 255 } else { 0 }
    $g.DrawLine((Pen (8 + $rnd.Next(16)) $v $v $v 0.7), $c - 112, $yy, $c + 112, $yy)
}
$g.Restore($state)
$g.DrawLine((Pen 140 255 255 255 1.2), $c - 86, $c - 22, $c + 86, $c - 22)

$rail = Poly @((P ($c - 108) ($c + 86)), (P ($c + 108) ($c + 86)), (P ($c + 108) ($c + 102)), (P ($c - 108) ($c + 102)))
Part $rail (Steel (P 0 ($c + 86)) (P 0 ($c + 102))) 3
$g.DrawLine((Pen 120 255 255 255 1), $c - 106, $c + 88, $c + 106, $c + 88)
foreach ($x in @(($c - 84), ($c - 42), ($c + 42), ($c + 84))) { Rivet $x ($c + 94) 4 'bronze' }
foreach ($x in @(($c - 105), ($c + 81))) {
    $plate = Poly @((P $x ($c + 6)), (P ($x + 24) ($c + 6)), (P ($x + 24) ($c + 30)), (P $x ($c + 30)))
    Part $plate (Steel (P $x ($c + 6)) (P ($x + 24) ($c + 30))) 3
    Rivet ($x + 12) ($c + 18) 4.5 'iron'
}
foreach ($x in @(($c - 42), ($c + 42))) { Rivet $x ($c - 30) 5 'bronze' }

# latch with a cut blue stone
$latch = Poly @((P ($c - 20) ($c - 10)), (P ($c + 20) ($c - 10)), (P ($c + 20) ($c + 40)), (P ($c - 20) ($c + 40)))
Part $latch (Steel (P ($c - 20) ($c - 10)) (P ($c + 20) ($c + 40))) 3
$gy = $c + 15
$g.FillPolygon((Brush 255 18 40 78), [System.Drawing.PointF[]]@((P $c ($gy - 13)), (P ($c + 11) $gy), (P $c ($gy + 13)), (P ($c - 11) $gy)))
$g.FillPolygon((Brush 255 70 130 196), [System.Drawing.PointF[]]@((P $c ($gy - 13)), (P ($c + 11) $gy), (P $c $gy)))
$g.FillPolygon((Brush 255 40 90 156), [System.Drawing.PointF[]]@((P $c ($gy - 13)), (P ($c - 11) $gy), (P $c $gy)))
$g.FillPolygon((Brush 255 28 64 120), [System.Drawing.PointF[]]@((P $c ($gy + 13)), (P ($c + 11) $gy), (P $c $gy)))
$g.DrawPolygon((Pen 220 20 20 26 1.2), [System.Drawing.PointF[]]@((P $c ($gy - 13)), (P ($c + 11) $gy), (P $c ($gy + 13)), (P ($c - 11) $gy)))
$g.DrawLine((Pen 170 230 245 255 1), $c - 6, $gy - 5, $c - 2, $gy - 9)

# vignette
$vig = New-Object System.Drawing.Drawing2D.GraphicsPath
$vig.AddEllipse(-180, -180, $size + 360, $size + 360)
$vb = New-Object System.Drawing.Drawing2D.PathGradientBrush $vig
$vb.CenterColor = Color 0 0 0 0
$vb.SurroundColors = @(Color 170 0 0 0)
$g.FillRectangle($vb, 0, 0, $size, $size)

$g.Dispose()
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
