param(
    [Parameter(Mandatory)][string]$Godot,
    [string]$FFmpeg,
    [switch]$Movie,
    [switch]$InteractionChecks,
    [string]$Resolution = "1280x720",
    [string]$OutputDir
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (!$OutputDir) { $OutputDir = Join-Path $project 'dist/media' }
$media = (New-Item -ItemType Directory -Path $OutputDir -Force).FullName
$tag = "chemical-lab-qa-" + [guid]::NewGuid().ToString('N')
$stage = (New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) $tag)).FullName
foreach ($path in 'assets','data','scenes','src','tests','icon.svg','icon.svg.import','project.godot') {
    Copy-Item -LiteralPath (Join-Path $project $path) -Destination $stage -Recurse
}
$config = "[application]`nconfig/name=`"$tag`""
[IO.File]::WriteAllText((Join-Path $stage 'override.cfg'), $config)
$oldMedia = $env:CHEM_LAB_MEDIA
try {
    $env:CHEM_LAB_MEDIA = $media
    $override = Join-Path $stage 'override.cfg'
    [IO.File]::WriteAllText($override, $config + "`n[gui]`ntheme/custom=`"`"")
    & $Godot --headless --editor --path $stage --import
    if ($LASTEXITCODE) { throw "Import failed: $LASTEXITCODE" }
    [IO.File]::WriteAllText($override, $config)
    if ($InteractionChecks) {
        & $Godot --headless --path $stage res://scenes/interaction_regression.tscn
        if ($LASTEXITCODE) { throw "Interaction checks failed: $LASTEXITCODE" }
        return
    }
    $run = @('--path', $stage, '--resolution', $Resolution, '--fixed-fps', '24', '--disable-vsync', '--quit-after', '9500')
    $avi = Join-Path $stage 'session.avi'
    if ($Movie) {
        if (!$FFmpeg) { throw 'Supply -FFmpeg to encode recordings' }
        $run += @('--write-movie', $avi)
    }
    $log = & $Godot @run res://tests/playthrough.tscn 2>&1 | Tee-Object -FilePath (Join-Path $stage 'run.log')
    $log | Write-Output
    if ($LASTEXITCODE -or !($log -match 'PLAYTHROUGH OK') -or ($log -match '^(SCRIPT )?ERROR:')) { throw "Playthrough failed. See $stage" }
    if ($Movie) {
        $frames = @{}
        foreach ($line in $log) {
            if ($line -match '^FRAME (\w+) (\d+)') { $frames[$Matches[1]] = [int]$Matches[2] }
        }
        foreach ($clip in @(@('01-core-loop', 'core', 'mixed'), @('02-game-loop', 'game', 'reward'), @('03-user-flow', 'start', 'end'))) {
            $at = [double]$frames[$clip[1]] / 24
            $duration = [double]$frames[$clip[2]] / 24 - $at
            if ($duration -le 0) { throw "Invalid capture interval: $clip" }
            & $FFmpeg -hide_banner -loglevel error -y -ss $at -i $avi -t $duration -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -c:a aac -movflags +faststart (Join-Path $media ($clip[0] + '.mp4'))
            if ($LASTEXITCODE) { throw "Encoding failed: $clip" }
        }
    }
    Write-Output "Media: $media"
} finally {
    $env:CHEM_LAB_MEDIA = $oldMedia
    Write-Output "Isolated QA directory: $stage"
}
