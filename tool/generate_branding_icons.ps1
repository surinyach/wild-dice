# Regenerate launcher icons from the same artwork used by the main menu.
# Run from any directory with PowerShell on Windows; no packages are required.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$source = [System.Drawing.Image]::FromFile((Join-Path $root 'assets/images/wild_dice_logo.png'))
$background = [System.Drawing.Color]::FromArgb(16, 41, 29)

function New-BrandIcon([int]$size, [double]$scale, [bool]$transparent) {
    $format = if ($transparent) { [System.Drawing.Imaging.PixelFormat]::Format32bppArgb } else { [System.Drawing.Imaging.PixelFormat]::Format24bppRgb }
    $bitmap = [System.Drawing.Bitmap]::new($size, $size, $format)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear($(if ($transparent) { [System.Drawing.Color]::Transparent } else { $background }))
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $extent = [single]($size * $scale)
    $offset = [single](($size - $extent) / 2)
    $graphics.DrawImage($source, [System.Drawing.RectangleF]::new($offset, $offset, $extent, $extent))
    $graphics.Dispose()
    return $bitmap
}

function Save-BrandIcon([string]$path, [int]$size, [double]$scale = 0.94, [bool]$transparent = $false) {
    $fullPath = Join-Path $root $path
    [System.IO.Directory]::CreateDirectory((Split-Path -Parent $fullPath)) | Out-Null
    $bitmap = New-BrandIcon $size $scale $transparent
    $bitmap.Save($fullPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()
}

$ios = Get-Content (Join-Path $root 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json') -Raw | ConvertFrom-Json
foreach ($entry in $ios.images) {
    $points = [double](($entry.size -split 'x')[0])
    $factor = [int]($entry.scale -replace 'x', '')
    Save-BrandIcon "ios/Runner/Assets.xcassets/AppIcon.appiconset/$($entry.filename)" ([int]($points * $factor))
}
foreach ($size in @(16, 32, 64, 128, 256, 512, 1024)) {
    Save-BrandIcon "macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_$size.png" $size
}
foreach ($density in @(@('mdpi',48,108), @('hdpi',72,162), @('xhdpi',96,216), @('xxhdpi',144,324), @('xxxhdpi',192,432))) {
    Save-BrandIcon "android/app/src/main/res/mipmap-$($density[0])/ic_launcher.png" $density[1] 0.82
    Save-BrandIcon "android/app/src/main/res/mipmap-$($density[0])/ic_launcher_foreground.png" $density[2] 0.58 $true
}
foreach ($size in @(192, 512)) {
    Save-BrandIcon "web/icons/Icon-$size.png" $size
    Save-BrandIcon "web/icons/Icon-maskable-$size.png" $size 0.74
}
Save-BrandIcon 'web/favicon.png' 48

# Windows ICO embeds multiple PNGs so Explorer can choose its preferred size.
$images = @()
foreach ($size in @(16, 24, 32, 48, 64, 128, 256)) {
    $bitmap = New-BrandIcon $size 0.94 $false
    $stream = [System.IO.MemoryStream]::new()
    $bitmap.Save($stream, [System.Drawing.Imaging.ImageFormat]::Png)
    $images += ,@($size, $stream.ToArray())
    $stream.Dispose()
    $bitmap.Dispose()
}
$file = [System.IO.File]::Create((Join-Path $root 'windows/runner/resources/app_icon.ico'))
$writer = [System.IO.BinaryWriter]::new($file)
$writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]$images.Count)
$offset = 6 + 16 * $images.Count
foreach ($item in $images) {
    $dimension = if ($item[0] -eq 256) { 0 } else { $item[0] }
    $writer.Write([byte]$dimension); $writer.Write([byte]$dimension)
    $writer.Write([byte]0); $writer.Write([byte]0)
    $writer.Write([uint16]1); $writer.Write([uint16]32)
    $writer.Write([uint32]$item[1].Length); $writer.Write([uint32]$offset)
    $offset += $item[1].Length
}
foreach ($item in $images) { $writer.Write([byte[]]$item[1]) }
$writer.Dispose()
$source.Dispose()
