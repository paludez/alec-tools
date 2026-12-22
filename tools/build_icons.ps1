# Draws our own icons (tools\make_icons.py -> icons\*.svg) and packs them into AlecTools\icons\AlecTools.rcc, seen in Max as :/AlecTools/<Macro>.svg.
$ErrorActionPreference = 'Stop'
$root   = Split-Path $PSScriptRoot -Parent
$python = Join-Path $root '.tools\python'
$qrc    = Join-Path $root 'icons\AlecTools.qrc'
$rcc    = Join-Path $root 'AlecTools\icons\AlecTools.rcc'

& (Join-Path $python 'python.exe') (Join-Path $PSScriptRoot 'make_icons.py')
if ($LASTEXITCODE -ne 0) { throw "make_icons.py failed" }

$files = Get-ChildItem (Join-Path $root 'icons\*.svg') | Sort-Object Name | ForEach-Object { "<file>$($_.Name)</file>" }
Set-Content $qrc "<RCC><qresource prefix=`"/AlecTools`">$($files -join '')</qresource></RCC>" -Encoding ascii
New-Item -ItemType Directory (Split-Path $rcc) -Force | Out-Null
# format 1 keeps no file times, so the same icons always give the same file
& (Join-Path $python 'Scripts\pyside6-rcc.exe') --binary --format-version 1 -o $rcc $qrc
if ($LASTEXITCODE -ne 0) { throw "pyside6-rcc failed" }
Remove-Item $qrc
Write-Host "Built AlecTools.rcc  ($($files.Count) icons)"
