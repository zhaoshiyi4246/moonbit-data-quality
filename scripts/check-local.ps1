# Recheck this project's existing Windows toolchain. No installation or downloads.
[CmdletBinding(DefaultParameterSetName='All')]
param(
    [Parameter(ParameterSetName='Quickstart')][switch]$Quickstart,
    [Parameter(ParameterSetName='KeyAudit')][switch]$KeyAudit,
    [Parameter(ParameterSetName='JsonTable')][switch]$JsonTable,
    [Parameter(ParameterSetName='JsonReport')][switch]$JsonReport,
    [ValidateSet('wasm','js')][string]$Target = 'wasm'
)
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

    if ($Target -eq 'js' -and !(Get-Command node.exe -CommandType Application -ErrorAction SilentlyContinue)) {
        throw 'The JS target needs an existing Node.js runtime on PATH.'
    }
    $example = switch ($PSCmdlet.ParameterSetName) {
        'Quickstart' { 'cmd/quickstart' }
        'KeyAudit'   { 'cmd/key_audit' }
        'JsonTable'  { 'cmd/json_table' }
        'JsonReport' { 'cmd/json_report' }
    }
    if ($example) {
        & $moon run --frozen --target $Target $example
        if ($LASTEXITCODE) { throw "moon run $example failed" }
        return
    }
    & $moon version
    if ($LASTEXITCODE) { throw 'moon version failed' }
    & $moon check --frozen --target $Target --deny-warn --no-mbti
    if ($LASTEXITCODE) { throw 'moon check failed' }
    & $moon test --frozen --target $Target
    if ($LASTEXITCODE) { throw 'moon test failed' }
    & $moon build --frozen --target $Target
    if ($LASTEXITCODE) { throw 'moon build failed' }

    # Compare text examples literally. JSON object member order is not significant.
    . (Join-Path $PSScriptRoot 'report-example.ps1')
    $readme = (Get-Content -LiteralPath README.md -Raw -Encoding utf8).Replace("`r`n", "`n")
    $source = (Get-Content -LiteralPath cmd/quickstart/main.mbt -Raw -Encoding utf8).Replace("`r`n", "`n").TrimEnd()
    $sourceBlock = @('```moonbit', $source, '```') -join "`n"
    if (!$readme.Contains($sourceBlock)) { throw 'Quickstart source differs from README.md' }
    foreach ($example in 'cmd/quickstart','cmd/key_audit','cmd/json_table','cmd/json_report','cmd/demo') {
        $lines = @(& $moon run --frozen --target $Target $example)
        if ($LASTEXITCODE) { throw "moon run $example failed" }
        if ($example -eq 'cmd/json_report') {
            Assert-JsonReportExample (Get-JsonReportExample $readme) $lines
            & (Join-Path $PSScriptRoot 'test-report-example.ps1')
        } elseif ($example -ne 'cmd/demo') {
            $outputBlock = @('```text', ($lines -join "`n"), '```') -join "`n"
            if (!$readme.Contains($outputBlock)) { throw "$example output differs from README.md" }
        }
        $lines
        if ($example -ne 'cmd/demo') { Write-Output "$example stdout matches README.md." }
    }

    # The separate workspace resolves the dependency to this checkout.
    # Select just the consumer package so root tests are not counted twice.
    Write-Output 'Checking local/id_review as a separate module.'
    $consumer = 'examples/consumer'
    & $moon -C $consumer check --frozen --target $Target --deny-warn --no-mbti .
    if ($LASTEXITCODE) { throw 'Consumer check failed' }
    & $moon -C $consumer test --frozen --target $Target .
    if ($LASTEXITCODE) { throw 'Consumer tests failed' }
    & $moon -C $consumer build --frozen --target $Target .
    if ($LASTEXITCODE) { throw 'Consumer build failed' }
    $outputLines = @(& $moon -C $consumer run --frozen --target $Target .)
    if ($LASTEXITCODE) { throw 'Consumer run failed' }
    if ($outputLines.Count -ne 2 -or $outputLines[0] -cne 'review | changed=1') {
        throw 'Expected a review decision and one JSON summary'
    }
    $summary = @'
{
  "version": 1, "kind": "integer_key", "column": "id", "column_index": 1,
  "issue_count": 0, "conflict_count": 0, "truncated": false,
  "issues": [], "conflicts": []
}
'@
    Assert-JsonReportExample $summary @($outputLines[1])
    $outputLines
} finally {
    Pop-Location
    foreach ($name in $saved.Keys) {
        [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process')
    }
}
