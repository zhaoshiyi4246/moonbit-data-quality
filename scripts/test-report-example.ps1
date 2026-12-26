# Exercise the same check used on live stdout, without invoking MoonBit.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'report-example.ps1')
$readme = Get-Content -LiteralPath (Join-Path $PSScriptRoot '../README.md') -Raw -Encoding utf8
$example = Get-JsonReportExample $readme

# Use PowerShell objects only to generate test inputs. Both controls must pass
# against the original README text before any rejection can count as success.
$sample = ConvertFrom-Json -InputObject $example
$line = ConvertTo-Json -InputObject $sample -Depth 10 -Compress
Assert-JsonReportExample $example @($line)
$reordered = [ordered]@{ conflicts = $sample.conflicts }
foreach ($field in $sample.PSObject.Properties) { $reordered[$field.Name] = $field.Value }
$equivalent = ConvertTo-Json -InputObject $reordered -Depth 10 -Compress
$equivalent = $equivalent.Replace('integer_key', 'integer\u005fkey')
Assert-JsonReportExample $example @(" $equivalent ")

$invalid = [ordered]@{
    'string version'   = $line.Replace('"version":1', '"version":"1"')
    'boolean version'  = $line.Replace('"version":1', '"version":true')
    'array version'    = $line.Replace('"version":1', '"version":[1]')
    'decimal version'  = $line.Replace('"version":1', '"version":1.0')
    'wrong version'    = $line.Replace('"version":1', '"version":2')
    'root array'       = "[$line]"
    'wrong kind'       = $line.Replace('integer_key', 'validation')
    'array kind'       = $line.Replace('"integer_key"', '["integer_key"]')
    'case of key'      = $line.Replace('"kind"', '"Kind"')
    'issue count'      = $line.Replace('"issue_count":2', '"issue_count":1')
    'conflict count'   = $line.Replace('"conflict_count":2', '"conflict_count":0')
    'string count'     = $line.Replace('"issue_count":2', '"issue_count":"2"')
    'fractional count' = $line.Replace('"issue_count":2', '"issue_count":2.1')
    'truncated'        = $line.Replace('"truncated":true', '"truncated":false')
    'string boolean'   = $line.Replace('"is_new":true', '"is_new":"true"')
    'string null'      = $line.Replace('"first_exact_row":null', '"first_exact_row":"null"')
    'wrong reason'     = $line.Replace('empty string', 'Empty string')
    'extra field'      = $line.Replace('"row":3', '"row":3,"extra":1')
    'duplicate key'    = $line.Replace('"row":3', '"row":3,"r\u006fw":3')
    'wrong row'        = $line.Replace('"row":3', '"row":4')
    'wrong origin'     = $line.Replace('"first_raw":"01"', '"first_raw":"1"')
    'number as raw'    = $line.Replace('"first_raw":"01"', '"first_raw":1')
    'invalid JSON'     = $line.Substring(1)
    'two documents'    = "$line $line"
    'extra line'       = @($line, '')
    'no output'        = @()
}
$conflicts = $sample.conflicts
$sample.conflicts = @($conflicts[1], $conflicts[0])
$invalid['conflict order'] = ConvertTo-Json -InputObject $sample -Depth 10 -Compress
$sample.conflicts = @($conflicts[0])
$invalid['short array'] = ConvertTo-Json -InputObject $sample -Depth 10 -Compress
$sample.conflicts = $conflicts
$invalid['missing field'] = $line -replace '"actual":"",|,"actual":""', ''
$sample.issues = $sample.issues[0]
$invalid['object for array'] = ConvertTo-Json -InputObject $sample -Depth 10 -Compress

foreach ($case in $invalid.GetEnumerator()) {
    try { Assert-JsonReportExample $example $case.Value }
    catch { continue }
    throw "Report check accepted invalid case '$($case.Key)'"
}
Write-Output "JSON example controls accepted: 2. Mutations rejected: $($invalid.Count)."
