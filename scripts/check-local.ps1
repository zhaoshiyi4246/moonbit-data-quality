# Recheck this project's existing Windows toolchain. No installation or downloads.
param([switch]$Quickstart)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$tools = Join-Path $project '.tools'
$toolchain = Join-Path $tools 'moon'
$bin = Join-Path $toolchain 'bin'
$moon = Join-Path $bin 'moon.exe'
if (!(Test-Path -LiteralPath (Join-Path $toolchain 'lib/core/moon.mod'))) {
    throw 'Missing local MoonBit standard library. See README.md for the existing-toolchain commands.'
}
$manifest = Get-Content -LiteralPath (Join-Path $tools 'moonbit-windows-x86_64.sha256')
foreach ($exe in 'moon.exe','moonc.exe','mooninfo.exe','moonrun.exe') {
    $digest = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $bin $exe)).Hash
    if ($manifest -notcontains "$digest  ./$exe") { throw "SHA-256 mismatch for $exe" }
}

$saved = @{}
foreach ($name in 'MOON_HOME','MOON_TOOLCHAIN_ROOT','PATH','TEMP','TMP','NO_COLOR') {
    $saved[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
}
Push-Location -LiteralPath $project
try {
    $env:MOON_HOME = $toolchain
    $env:MOON_TOOLCHAIN_ROOT = $toolchain
    $env:PATH = "$bin;$env:PATH"
    $env:TEMP = Join-Path $tools 'tmp'
    $env:TMP = $env:TEMP
    $env:NO_COLOR = '1'
    [void][IO.Directory]::CreateDirectory($env:TEMP)

    if (!$Quickstart) {
        & $moon version
        if ($LASTEXITCODE) { throw 'moon version failed' }
        & $moon check --frozen --deny-warn
        if ($LASTEXITCODE) { throw 'moon check failed' }
        & $moon test --frozen
        if ($LASTEXITCODE) { throw 'moon test failed' }
        & $moon build --frozen
        if ($LASTEXITCODE) { throw 'moon build failed' }
    }

    $lines = @(& $moon run --frozen cmd/quickstart)
    if ($LASTEXITCODE) { throw 'moon run cmd/quickstart failed' }
    $lines
    if (!$Quickstart) {
        # Check the executable's actual stdout as well as its MoonBit test.
        $readme = (Get-Content -LiteralPath README.md -Raw -Encoding utf8).Replace("`r`n", "`n")
        $source = (Get-Content -LiteralPath cmd/quickstart/main.mbt -Raw -Encoding utf8).Replace("`r`n", "`n").TrimEnd()
        $sourceBlock = @('```moonbit', $source, '```') -join "`n"
        $outputBlock = @('```text', ($lines -join "`n"), '```') -join "`n"
        if (!$readme.Contains($sourceBlock)) { throw 'Quickstart source differs from README.md' }
        if (!$readme.Contains($outputBlock)) { throw 'Quickstart output differs from README.md' }
        Write-Output 'Quickstart source and stdout match README.md.'
        & $moon run --frozen cmd/demo
        if ($LASTEXITCODE) { throw 'moon run cmd/demo failed' }
    }
} finally {
    Pop-Location
    foreach ($name in $saved.Keys) {
        [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process')
    }
}
