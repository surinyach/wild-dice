Add-Type -AssemblyName System.Drawing.Common
$sourceDir = $PSScriptRoot
$destinationDir = Join-Path $PSScriptRoot '..\..\images\roulette_jungle'
New-Item -ItemType Directory -Force -Path $destinationDir | Out-Null

Get-ChildItem -LiteralPath $sourceDir -Filter '*_source.png' | ForEach-Object {
    $source = [System.Drawing.Bitmap]::new($_.FullName)
    try {
        $scale = [Math]::Min(1.0, 1024.0 / [Math]::Max($source.Width, $source.Height))
        $width = [Math]::Max(1, [int][Math]::Round($source.Width * $scale))
        $height = [Math]::Max(1, [int][Math]::Round($source.Height * $scale))
        $output = [System.Drawing.Bitmap]::new($width, $height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            $graphics = [System.Drawing.Graphics]::FromImage($output)
            try {
                $graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
                $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $graphics.DrawImage($source, 0, 0, $width, $height)
            } finally { $graphics.Dispose() }
            $name = $_.Name.Replace('_source.png', '.png')
            $output.Save((Join-Path $destinationDir $name), [System.Drawing.Imaging.ImageFormat]::Png)
        } finally { $output.Dispose() }
    } finally { $source.Dispose() }
}
