# Draws the Nate's Toolkit project logo (512x512 PNG) used as the CurseForge avatar.
# A toolbox with a crossed wrench and hammer inside a silver octagon frame edged in brown, bolted together with
# bronze clamps and rivets, on a deep blue background.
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
# --- Toolbox: Nate's Toolkit's purpose. Crossed wrench and hammer behind a brown box with silver fittings. ---
function Steel($a, $b) { New-Object System.Drawing.Drawing2D.LinearGradientBrush $a, $b, (Color 255 236 240 246), (Color 255 110 116 130) }
function Brown($a, $b) { New-Object System.Drawing.Drawing2D.LinearGradientBrush $a, $b, (Color 255 158 106 64), (Color 255 76 46 24) }
function Outline($w) {
    $p = New-Object System.Drawing.Pen (Color 255 25 22 24), $w
    $p.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Miter
    $p
}
function Shape($pts) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddPolygon([System.Drawing.PointF[]]$pts)
    $path
}
# Draws in a frame turned to $angle around ($x, $y), so tools are drawn along +x.
function Along($x, $y, $angle, [scriptblock]$draw) {
    $state = $g.Save()
    $g.TranslateTransform($x, $y)
    $g.RotateTransform($angle)
    & $draw
    $g.Restore($state)
}

# wrench, handle hidden behind the box, open jaw at the top left
Along ($c + 40) ($c + 60) -135 {
    $L = 175
    $shaft = Shape @((P 0 -10), (P $L -10), (P $L 10), (P 0 10))
    $g.FillPath((Steel (P 0 -10) (P 0 10)), $shaft); $g.DrawPath((Outline 3), $shaft)
    $head = Shape @((P ($L - 6) -15), (P ($L + 8) -31), (P ($L + 40) -31), (P ($L + 40) -11), (P ($L + 16) -11),
        (P ($L + 16) 11), (P ($L + 40) 11), (P ($L + 40) 31), (P ($L + 8) 31), (P ($L - 6) 15))
    $g.FillPath((Steel (P 0 -31) (P 0 31)), $head); $g.DrawPath((Outline 3), $head)
}
# hammer: wooden handle, squared steel sledge head with bevelled faces
Along ($c - 40) ($c + 60) -45 {
    $L = 165
    $handle = Shape @((P 0 -9), (P $L -9), (P $L 9), (P 0 9))
    $g.FillPath((Brown (P 0 -9) (P 0 9)), $handle); $g.DrawPath((Outline 3), $handle)
    $head = Shape @((P ($L - 14) -44), (P ($L + 14) -44), (P ($L + 20) -38), (P ($L + 20) 38), (P ($L + 14) 44),
        (P ($L - 14) 44), (P ($L - 20) 38), (P ($L - 20) -38))
    $g.FillPath((Steel (P ($L + 20) 0) (P ($L - 20) 0)), $head); $g.DrawPath((Outline 3), $head)
    $g.DrawLine((Outline 2), ($L - 20), -30, ($L + 20), -30)
    $g.DrawLine((Outline 2), ($L - 20), 30, ($L + 20), 30)
}

# handle: a square bracket on two posts
$bracket = New-Object System.Drawing.Drawing2D.GraphicsPath
$bracket.AddLines([System.Drawing.PointF[]]@((P ($c - 42) ($c - 22)), (P ($c - 42) ($c - 62)), (P ($c + 42) ($c - 62)), (P ($c + 42) ($c - 22))))
foreach ($layer in @(@(25, 22, 24, 17), @(150, 156, 170, 11), @(236, 240, 246, 3))) {
    $pen = New-Object System.Drawing.Pen (Color 255 $layer[0] $layer[1] $layer[2]), $layer[3]
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Miter
    $g.DrawPath($pen, $bracket)
}

# box body (brown) with a darker panel line, then the silver lid
$body = Shape @((P ($c - 105) $c), (P ($c + 105) $c), (P ($c + 105) ($c + 100)), (P ($c - 105) ($c + 100)))
$g.FillPath((Brown (P 0 $c) (P 0 ($c + 100))), $body)
$g.DrawLine((New-Object System.Drawing.Pen (Color 160 40 24 12), 3), $c - 105, $c + 52, $c + 105, $c + 52)
$g.DrawPath((Outline 4), $body)
$lid = Shape @((P ($c - 88) ($c - 24)), (P ($c + 88) ($c - 24)), (P ($c + 112) ($c + 4)), (P ($c - 112) ($c + 4)))
$g.FillPath((Steel (P 0 ($c - 24)) (P 0 ($c + 4))), $lid)
$g.DrawPath((Outline 4), $lid)
$g.DrawLine((New-Object System.Drawing.Pen (Color 170 255 255 255), 2), $c - 84, $c - 20, $c + 84, $c - 20)
# silver bottom rail and corner plates, riveted
$rail = Shape @((P ($c - 108) ($c + 86)), (P ($c + 108) ($c + 86)), (P ($c + 108) ($c + 102)), (P ($c - 108) ($c + 102)))
$g.FillPath((Steel (P 0 ($c + 86)) (P 0 ($c + 102))), $rail); $g.DrawPath((Outline 3), $rail)
foreach ($x in @(($c - 105), ($c + 81))) {
    $plate = Shape @((P $x ($c + 6)), (P ($x + 24) ($c + 6)), (P ($x + 24) ($c + 30)), (P $x ($c + 30)))
    $g.FillPath((Steel (P 0 ($c + 6)) (P 0 ($c + 30))), $plate); $g.DrawPath((Outline 3), $plate)
    Rivet ($x + 12) ($c + 18) 5 'iron'
}
foreach ($x in @(($c - 84), ($c - 42), ($c + 42), ($c + 84))) { Rivet $x ($c + 94) 4.5 'bronze' }
foreach ($x in @(($c - 42), ($c + 42))) { Rivet $x ($c - 30) 5.5 'bronze' }
# latch plate with a blue gem, a nod to the old beam
$latch = Shape @((P ($c - 20) ($c - 10)), (P ($c + 20) ($c - 10)), (P ($c + 20) ($c + 40)), (P ($c - 20) ($c + 40)))
$g.FillPath((Steel (P 0 ($c - 10)) (P 0 ($c + 40))), $latch); $g.DrawPath((Outline 3), $latch)
$gy = $c + 15
for ($i = 0; $i -lt 6; $i++) {
    $s = 26 - $i * 3
    $g.FillPolygon((New-Object System.Drawing.SolidBrush (Color (14 + $i * 10) 110 200 255)), [System.Drawing.PointF[]]@((P $c ($gy - $s)), (P ($c + $s) $gy), (P $c ($gy + $s)), (P ($c - $s) $gy)))
}
$gem = Shape @((P $c ($gy - 13)), (P ($c + 11) $gy), (P $c ($gy + 13)), (P ($c - 11) $gy))
$g.FillPath((New-Object System.Drawing.Drawing2D.LinearGradientBrush (P 0 ($gy - 13)), (P 0 ($gy + 13)), (Color 255 220 245 255), (Color 255 30 110 220)), $gem)
$g.DrawPath((Outline 2), $gem)

# NTK's four-point star above the handle
$sx = $c; $sy = $c - 112; $sr = 34; $k = 8
$g.FillPolygon((New-Object System.Drawing.SolidBrush (Color 255 240 244 250)), [System.Drawing.PointF[]]@(
    (P $sx ($sy - $sr)), (P ($sx + $k) ($sy - $k)), (P ($sx + $sr) $sy), (P ($sx + $k) ($sy + $k)),
    (P $sx ($sy + $sr)), (P ($sx - $k) ($sy + $k)), (P ($sx - $sr) $sy), (P ($sx - $k) ($sy - $k))))

$g.Dispose()
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
