param([string]$Godot = 'godot')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$dist = Join-Path $root 'dist'
$out = Join-Path $dist 'windows'
$exe = Join-Path $out 'Chemical Lab.exe'
New-Item -ItemType Directory -Force -Path $out | Out-Null
New-Item -ItemType File -Force -Path (Join-Path $dist '.gdignore') | Out-Null

function Invoke-Godot([string[]]$RunArgs, [string]$LogName) {
    $engine = (Get-Command $Godot -ErrorAction Stop).Source
    $log = Join-Path $dist ($LogName + '.log')
    $errLog = Join-Path $dist ($LogName + '.err')
    $quoted = $RunArgs | ForEach-Object { '"' + $_ + '"' }
    $process = Start-Process -FilePath $engine -ArgumentList $quoted -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError $errLog -PassThru -Wait
    if ($process.ExitCode -ne 0) {
        Get-Content -LiteralPath $errLog | Write-Output
        throw "Godot $LogName failed: $($process.ExitCode). See $log and $errLog"
    }
}

Invoke-Godot @('--headless', '--editor', '--path', $root, '--import') 'import'
Invoke-Godot @('--headless', '--path', $root, '--export-release', 'Windows Desktop', $exe) 'export'
if (!(Test-Path -LiteralPath $exe)) { throw 'Windows export did not produce an EXE.' }

Copy-Item -LiteralPath (Join-Path $root 'licenses') -Destination $out -Recurse -Force
Copy-Item -LiteralPath (Join-Path $root 'docs/PLAY.txt') -Destination $out -Force
Compress-Archive -Path "$out/*" -DestinationPath (Join-Path $dist 'Chemical-Lab-Windows-x64.zip') -Force
