param([string]$Godot = 'godot')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$dist = Join-Path $root 'dist'
$out = Join-Path $dist 'windows'
$exe = Join-Path $out 'Chemical Lab.exe'
New-Item -ItemType Directory -Force -Path $out | Out-Null
New-Item -ItemType File -Force -Path (Join-Path $dist '.gdignore') | Out-Null

& $Godot --headless --path $root --import
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed.' }
& $Godot --headless --path $root --export-release 'Windows Desktop' $exe
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $exe)) { throw 'Windows export failed.' }

Copy-Item -LiteralPath (Join-Path $root 'licenses') -Destination $out -Recurse -Force
Copy-Item -LiteralPath (Join-Path $root 'docs/PLAY.txt') -Destination $out -Force
Compress-Archive -Path "$out/*" -DestinationPath (Join-Path $dist 'Chemical-Lab-Windows-x64.zip') -Force
