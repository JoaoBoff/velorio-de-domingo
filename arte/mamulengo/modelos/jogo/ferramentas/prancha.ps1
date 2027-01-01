param([string[]]$Nomes, [string]$Saida, [int]$Colunas = 3, [int]$Largura = 480)
Add-Type -AssemblyName System.Drawing
$alt = [int]($Largura * 1.25)
$linhas = [Math]::Ceiling($Nomes.Count / $Colunas)
$bmp = New-Object Drawing.Bitmap ($Colunas * $Largura), ($linhas * $alt)
$g = [Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode = 'HighQualityBicubic'; $g.Clear([Drawing.Color]::FromArgb(30, 20, 32))
$i = 0
foreach ($n in $Nomes) {
  $img = [Drawing.Image]::FromFile((Join-Path $PSScriptRoot "..\retratos\$n.png"))
  $g.DrawImage($img, ($i % $Colunas) * $Largura, [Math]::Floor($i / $Colunas) * $alt, $Largura, $alt)
  $img.Dispose(); $i++
}
$bmp.Save($Saida); $g.Dispose(); $bmp.Dispose()