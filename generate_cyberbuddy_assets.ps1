Add-Type -AssemblyName System.Drawing

$srcLogo = "C:\Users\cw\.gemini\antigravity-ide\brain\54e9956b-a3e2-4b3a-b086-42512fb5781e\.user_uploaded\media_1787496205531.jpg"
$outDir = "e:\ALL HOSTED\PARIYOJANA END USER\playstore_assets"
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir | Out-Null
}

# Copy to branding assets
Copy-Item $srcLogo "e:\ALL HOSTED\PARIYOJANA END USER\assets\branding\cyber_buddy_logo.jpg" -Force

# 1. Generate Developer Icon (512 x 512 px)
$iconBmp = New-Object System.Drawing.Bitmap(512, 512)
$g = [System.Drawing.Graphics]::FromImage($iconBmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

$whiteBg = [System.Drawing.Color]::FromArgb(255, 255, 255, 255)
$g.Clear($whiteBg)

$logoImg = [System.Drawing.Image]::FromFile($srcLogo)
$g.DrawImage($logoImg, 0, 0, 512, 512)

$iconOutPath = Join-Path $outDir "developer_icon_512.png"
$iconBmp.Save($iconOutPath, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$iconBmp.Dispose()
Write-Host "Created $iconOutPath"

# 2. Generate Developer Header (4096 x 2304 px)
$hdrWidth = 4096
$hdrHeight = 2304
$hdrBmp = New-Object System.Drawing.Bitmap($hdrWidth, $hdrHeight)
$gh = [System.Drawing.Graphics]::FromImage($hdrBmp)
$gh.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$gh.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$gh.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

# Dark cyber gradient background
$gradRect = New-Object System.Drawing.Rectangle(0, 0, $hdrWidth, $hdrHeight)
$cTop = [System.Drawing.Color]::FromArgb(255, 10, 15, 26)
$cBot = [System.Drawing.Color]::FromArgb(255, 18, 28, 48)
$linBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($gradRect, $cTop, $cBot, 45.0)
$gh.FillRectangle($linBrush, $gradRect)
$linBrush.Dispose()

# Draw Logo on the left
$gh.DrawImage($logoImg, 380, 452, 1400, 1400)

# Draw Typography on the right
$titleFont = New-Object System.Drawing.Font("Arial", 145, [System.Drawing.FontStyle]::Bold)
$taglineFont = New-Object System.Drawing.Font("Arial", 65, [System.Drawing.FontStyle]::Bold)
$descFont = New-Object System.Drawing.Font("Arial", 52, [System.Drawing.FontStyle]::Regular)
$featureFont = New-Object System.Drawing.Font("Arial", 46, [System.Drawing.FontStyle]::Regular)

$cyanBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 0, 212, 255))
$whiteBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 255, 255))
$saffronBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 130, 45))
$grayBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 165, 185, 210))

$gh.DrawString("CYBER_BUDDY", $titleFont, $cyanBrush, 1950, 620)
$gh.DrawString("STAY SECURE  *  STRIKE DIGITAL", $taglineFont, $saffronBrush, 1960, 840)
$gh.DrawString("Creators of PARIYOJANA (Plan of Action)", $descFont, $whiteBrush, 1960, 990)
$gh.DrawString("Sovereign Focus, Productivity and Research Vault", $descFont, $grayBrush, 1960, 1090)
$gh.DrawString("100% Offline-First  |  256-bit AES Encryption  |  BYOK AI", $featureFont, $whiteBrush, 1960, 1260)

$titleFont.Dispose()
$taglineFont.Dispose()
$descFont.Dispose()
$featureFont.Dispose()
$cyanBrush.Dispose()
$whiteBrush.Dispose()
$saffronBrush.Dispose()
$grayBrush.Dispose()
$logoImg.Dispose()

# Save header as high quality JPEG under 1MB
$hdrOutPath = Join-Path $outDir "developer_header_4096x2304.jpg"
$jpgEncoder = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.FormatDescription -eq "JPEG" }
$encoderParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
$encoderParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, 88)

$hdrBmp.Save($hdrOutPath, $jpgEncoder, $encoderParams)
$gh.Dispose()
$hdrBmp.Dispose()
Write-Host "Created $hdrOutPath successfully."
