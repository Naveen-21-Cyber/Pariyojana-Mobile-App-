Add-Type -AssemblyName System.Drawing

$outDir = "e:\ALL HOSTED\PARIYOJANA END USER\playstore_assets"
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir | Out-Null
}

# 1. Create Developer Icon 512x512 (Solid Dark Charcoal Background, Not Transparent)
$iconBmp = New-Object System.Drawing.Bitmap(512, 512)
$g = [System.Drawing.Graphics]::FromImage($iconBmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

$darkBg = [System.Drawing.Color]::FromArgb(255, 14, 18, 23)
$g.Clear($darkBg)

$srcIconPath = "e:\ALL HOSTED\PARIYOJANA END USER\assets\branding\app_icon.png"
if (Test-Path $srcIconPath) {
    $srcImg = [System.Drawing.Image]::FromFile($srcIconPath)
    $g.DrawImage($srcImg, 32, 32, 448, 448)
    $srcImg.Dispose()
}

$iconOutPath = Join-Path $outDir "developer_icon_512.png"
$iconBmp.Save($iconOutPath, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$iconBmp.Dispose()
Write-Host "Created $iconOutPath successfully."

# 2. Create Header Image 4096 x 2304 (16:9 banner)
$hdrWidth = 4096
$hdrHeight = 2304
$hdrBmp = New-Object System.Drawing.Bitmap($hdrWidth, $hdrHeight)
$gh = [System.Drawing.Graphics]::FromImage($hdrBmp)
$gh.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$gh.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$gh.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

# Dark cyber gradient background
$gradRect = New-Object System.Drawing.Rectangle(0, 0, $hdrWidth, $hdrHeight)
$cTop = [System.Drawing.Color]::FromArgb(255, 11, 14, 20)
$cBot = [System.Drawing.Color]::FromArgb(255, 20, 26, 36)
$linBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($gradRect, $cTop, $cBot, 45.0)
$gh.FillRectangle($linBrush, $gradRect)
$linBrush.Dispose()

# Draw Branding Text & Graphics
$titleFont = New-Object System.Drawing.Font("Arial", 150, [System.Drawing.FontStyle]::Bold)
$subFont = New-Object System.Drawing.Font("Arial", 80, [System.Drawing.FontStyle]::Bold)
$descFont = New-Object System.Drawing.Font("Arial", 52, [System.Drawing.FontStyle]::Regular)

$saffronBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 82, 43))
$whiteBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 245, 247, 250))
$cyanBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 0, 229, 255))
$grayBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 150, 165, 185))

# Draw Logo on the Left Center
if (Test-Path $srcIconPath) {
    $srcImg2 = [System.Drawing.Image]::FromFile($srcIconPath)
    $gh.DrawImage($srcImg2, 450, 650, 1000, 1000)
    $srcImg2.Dispose()
}

# Draw Typography on the Right
$gh.DrawString("CYBER_BUDDY", $titleFont, $saffronBrush, 1600, 720)
$gh.DrawString("PARIYOJANA (परियोजना)", $subFont, $whiteBrush, 1610, 960)
$gh.DrawString("Sovereign Focus, Productivity & Research Vault", $descFont, $cyanBrush, 1610, 1100)
$gh.DrawString("100% Offline-First | 256-bit AES Encryption | BYOK AI", $descFont, $grayBrush, 1610, 1220)

$titleFont.Dispose()
$subFont.Dispose()
$descFont.Dispose()
$saffronBrush.Dispose()
$whiteBrush.Dispose()
$cyanBrush.Dispose()
$grayBrush.Dispose()

$hdrOutPath = Join-Path $outDir "developer_header_4096x2304.jpg"

$jpgEncoder = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.FormatDescription -eq "JPEG" }
$encoderParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
$encoderParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, 88)

$hdrBmp.Save($hdrOutPath, $jpgEncoder, $encoderParams)
$gh.Dispose()
$hdrBmp.Dispose()
Write-Host "Created $hdrOutPath successfully."
