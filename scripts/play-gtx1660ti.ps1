<#
.SYNOPSIS
Conservative GTX 1660 Ti 6 GiB / Ryzen 9 4900H / 16 GiB RAM launch profile.
.EXAMPLE
.\scripts\play-gtx1660ti.ps1 -GameDir 'D:\Games\MyDump'
.EXAMPLE
.\scripts\play-gtx1660ti.ps1 -GameDir 'D:\Games\MyDump' -FrameGeneration
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$GameDir,
    [string]$Exe,
    [switch]$FrameGeneration
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$GameDir = (Resolve-Path -LiteralPath $GameDir).Path
$game = Join-Path $GameDir 'game_scarlett_master.exe'
if (-not (Test-Path -LiteralPath $game -PathType Leaf)) { throw "Missing '$game'." }
if (-not $Exe) {
    $Exe = @(
        (Join-Path $repo 'vodka.exe'),
        (Join-Path $repo 'target\x86_64-pc-windows-msvc\release\vodka.exe'),
        (Join-Path $repo 'target\release\vodka.exe')
    ) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
}
if (-not $Exe) { throw 'Build this checkout first (see docs/GTX1660TI.md), or pass -Exe.' }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$root = Split-Path -Parent $Exe
if (-not (Test-Path -LiteralPath (Join-Path $root 'D3D12\D3D12Core.dll') -PathType Leaf)) {
    throw "Install runtimes beside the selected executable: .\scripts\get-runtimes.ps1 -Destination '$root' -Components D3D12,FSR,SDL3"
}
$shaders = @((Join-Path $root 'shader-replace'), (Join-Path $repo 'target\shader-replace')) |
    Where-Object { Test-Path -LiteralPath (Join-Path $_ 'no-rt') -PathType Container } |
    Select-Object -First 1
if (-not $shaders) { throw 'The no-RT shader sidecars are missing. Rebuild this GTX checkout; upstream binaries are insufficient.' }
$fsr = @((Join-Path $root 'fsr'), (Join-Path $repo 'fsr')) |
    Where-Object { Test-Path -LiteralPath (Join-Path $_ 'amd_fidelityfx_loader_dx12.dll') -PathType Leaf } |
    Select-Object -First 1
if (-not $fsr) { throw "Install the FSR runtime: .\scripts\get-runtimes.ps1 -Destination '$root' -Components D3D12,FSR,SDL3" }
if (-not $env:LOCALAPPDATA) { throw 'LOCALAPPDATA is unavailable; this launcher requires Windows.' }

# Isolated saves/settings/cache prevent an upstream installation or RTX profile
# from re-enabling DLSS. All environment changes last only for this child run.
$base = Join-Path $env:LOCALAPPDATA 'vodka-gtx1660ti'
$profile = @{
    LARP_DATA_DIR = Join-Path $base 'data'
    LARP_CACHE_DIR = Join-Path $base 'cache'
    LARP_GAME_DIR = $GameDir
    LARP_SHADER_REPLACE = $shaders
    LARP_FSR_PATH = $fsr
    LARP_RESOLUTION = '1280x720'
    LARP_UPSCALER = 'fsr'
    LARP_UPSCALER_SCALE = '0.666667'
    LARP_TEXTURE_DETAIL = '2 levels down'
    LARP_FRAME_RATE = '30'
    LARP_FRAME_GENERATOR = 'fsr'
    LARP_FRAME_GENERATION = $(if ($FrameGeneration) { '2x' } else { 'off' })
    LARP_RR = 'off'
    LARP_REFLEX = 'off'
    LARP_RT = 'off'
    LARP_KEPT_MIPS_MB = '128'
    LARP_PIPELINE_WORKERS = '4'
    LARP_SUBRENDER_WORKERS = '6'
    LARP_LAZY_PIPELINES = '0'
    LARP_PERF_OVERLAY = '1'
    LARP_ULTRAWIDE = '0'
    LARP_DLSS_INT8 = 'off'
    LARP_MFG_UNLOCKER = $null
    LARP_XESS_FG = $null
    LARP_STREAMLINE_DIR = $null
}
$previous = @{}
foreach ($name in $profile.Keys) {
    $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
    [Environment]::SetEnvironmentVariable($name, $profile[$name], 'Process')
}
$result = 1
try {
    Write-Host 'GTX preset: 720p / FSR Quality / Series S / 30 FPS cap (not a performance guarantee).'
    Write-Host "Profile files: $base"
    Write-Host 'No-DXR rendering approximates ray visibility; RT lighting/shadows/reflections may differ.'
    Push-Location -LiteralPath $root
    try {
        & $Exe run $game --execute --console series-s --card-budget 4608 --stream-budget 2048
        $result = $LASTEXITCODE
    } finally { Pop-Location }
} finally {
    foreach ($name in $previous.Keys) {
        [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process')
    }
}
if ($result -ne 0) { throw "VODKA exited with code $result. Logs/data: $base" }
