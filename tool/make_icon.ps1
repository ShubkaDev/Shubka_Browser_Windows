Add-Type -AssemblyName System.Drawing

function New-BrowserMark {
    param([int]$Size, [bool]$WithBackground, [double]$Scale)

    $bmp = New-Object System.Drawing.Bitmap -ArgumentList $Size, $Size
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)

    if ($WithBackground) {
        $pad = [float]($Size * 0.047)
        $side = [float]($Size - (2 * $pad))
        $radius = [float]($Size * 0.21)
        $d = [float]($radius * 2)
        $right = [float]($pad + $side)
        $bottom = [float]($pad + $side)

        $path = New-Object System.Drawing.Drawing2D.GraphicsPath
        $path.AddArc($pad, $pad, $d, $d, 180, 90)
        $path.AddArc(($right - $d), $pad, $d, $d, 270, 90)
        $path.AddArc(($right - $d), ($bottom - $d), $d, $d, 0, 90)
        $path.AddArc($pad, ($bottom - $d), $d, $d, 90, 90)
        $path.CloseFigure()

        $p1 = New-Object System.Drawing.Point -ArgumentList 0, 0
        $p2 = New-Object System.Drawing.Point -ArgumentList $Size, $Size
        $c1 = [System.Drawing.ColorTranslator]::FromHtml('#2B49D6')
        $c2 = [System.Drawing.ColorTranslator]::FromHtml('#A62AFF')
        $c3 = [System.Drawing.ColorTranslator]::FromHtml('#E439B3')
        $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush -ArgumentList $p1, $p2, $c1, $c3
        $f = New-Object System.Drawing.Drawing2D.ColorBlend
        $f.Colors = @($c1, $c2, $c3)
        $f.Positions = @(0.0, 0.55, 1.0)
        $brush.InterpolationColors = $f
        $g.FillPath($brush, $path)
    }

    $cx = [float]($Size / 2)
    $cy = [float]($Size / 2)
    $s = [float]($Size * $Scale)
    # внешнее кольцо-бублик (мир)
    $ring = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::White), ([float]($Size*0.05))
    $ring.LineJoin = 'Round'
    $g.DrawEllipse($ring, [float]($cx - $s), [float]($cy - $s), [float]($s * 2), [float]($s * 2))

    # меридианы кольца
    $thin = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::White), ([float]($Size*0.028))
    $thin.LineJoin = 'Round'

    $mw = [float]($s * 0.30)
    $g.DrawEllipse($thin, [float]($cx - $mw), [float]($cy - $s), [float]($mw * 2), [float]($s * 2))
    $a = [float]($s * 0.60)
    $g.DrawEllipse($thin, [float]($cx - $a), [float]($cy - $s), [float]($a * 2), [float]($s * 2))

    # нижняя дуга экватора
    $g.DrawLine($thin, [float]($cx - $s), $cy, [float]($cx + $s), $cy)

    # стрелка-компас (свежий акцент)
    $needle = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::White)
    $half = [float]($s * 0.30)
    $tip = [float]($cy - $s * 0.62)
    $points = New-Object System.Drawing.PointF[] 4
    $points[0] = New-Object System.Drawing.PointF $cx, ($cy - $s)
    $points[1] = New-Object System.Drawing.PointF ($cx + $half), ($cy + $half)
    $points[2] = New-Object System.Drawing.PointF $cx, ($cy - $half)
    $points[3] = New-Object System.Drawing.PointF ($cx - $half), ($cy + $half)
    $g.FillPolygon($needle, $points)

    $tipPen = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::White), ([float]($Size*0.028))
    $tipPen.StartCap = 'Round'
    $tipPen.EndCap = 'Round'
    $g.DrawLine($tipPen, $cx, ($cy - $s), $cx, ($cy - $half))

    # центральная точка
    $g.FillEllipse($needle, [float]($cx - $Size*0.03), [float]($cy - $Size*0.03), [float]($Size*0.06), [float]($Size*0.06))

    $g.Dispose()
    return $bmp
}

$full = New-BrowserMark -Size 1024 -WithBackground $true -Scale 0.30
$full.Save((Join-Path $PSScriptRoot 'icon_1024.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$full.Dispose()

$fg = New-BrowserMark -Size 1024 -WithBackground $false -Scale 0.22
$fg.Save((Join-Path $PSScriptRoot 'icon_foreground.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$fg.Dispose()

Write-Output 'icons ready'