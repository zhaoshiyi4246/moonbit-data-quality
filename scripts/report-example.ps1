# Helpers for the fixed cmd/json_report example. Keep JSON tokens typed even
# for singleton arrays. Do not round-trip through PowerShell object properties.
function Get-JsonReportExample([string]$Readme) {
    $pattern = '(?ms)^<!-- cmd/json_report -->\r?\n```json\r?\n(.+?)\r?\n```\r?$'
    $blocks = [regex]::Matches($Readme, $pattern)
    if ($blocks.Count -ne 1) { throw 'Expected one marked cmd/json_report block in README.md' }
    return $blocks[0].Groups[1].Value
}

function Assert-ReportElement(
    [System.Text.Json.JsonElement]$Expected,
    [System.Text.Json.JsonElement]$Actual,
    [string]$Path
) {
    if ($Expected.ValueKind -ne $Actual.ValueKind) { throw "Wrong JSON type at $Path" }
    switch ($Expected.ValueKind) {
        'Object' {
            # Add rejects duplicate expected keys. Consume each exact key once
            # so that a repeated output key cannot hide a missing one.
            $fields = [Collections.Generic.Dictionary[string,System.Text.Json.JsonElement]]::new(
                [StringComparer]::Ordinal)
            foreach ($p in $Expected.EnumerateObject()) { $fields.Add($p.Name, $p.Value) }
            foreach ($p in $Actual.EnumerateObject()) {
                if (!$fields.ContainsKey($p.Name)) { throw "Unexpected or repeated key at $Path" }
                Assert-ReportElement $fields[$p.Name] $p.Value "$Path.$($p.Name)"
                [void]$fields.Remove($p.Name)
            }
            if ($fields.Count) { throw "Missing JSON field at $Path" }
        }
        'Array' {
            $length = $Expected.GetArrayLength()
            if ($length -ne $Actual.GetArrayLength()) { throw "Wrong array length at $Path" }
            for ($i = 0; $i -lt $length; $i++) {
                Assert-ReportElement $Expected[$i] $Actual[$i] "$Path[$i]"
            }
        }
        'Number' {
            # All numbers in this sample are signed 32-bit integer literals.
            $value = 0
            if (!$Actual.TryGetInt32([ref]$value) -or $Expected.GetInt32() -ne $value) {
                throw "Wrong integer at $Path"
            }
        }
        'String' {
            if (![string]::Equals($Expected.GetString(), $Actual.GetString(), [StringComparison]::Ordinal)) {
                throw "Wrong string at $Path"
            }
        }
        # True, False and Null are distinct ValueKinds, already compared above.
    }
}

function Assert-JsonReportExample([string]$Example, [string[]]$Lines) {
    if ($Lines.Count -ne 1 -or $Lines[0] -match '[\r\n]') { throw 'Expected one line of JSON' }
    $expected = [System.Text.Json.JsonDocument]::Parse($Example)
    try {
        $actual = [System.Text.Json.JsonDocument]::Parse($Lines[0])
        try {
            if ($expected.RootElement.ValueKind -ne [System.Text.Json.JsonValueKind]::Object) {
                throw 'Expected a JSON object in README.md'
            }
            Assert-ReportElement $expected.RootElement $actual.RootElement '$'
        } finally { $actual.Dispose() }
    } finally { $expected.Dispose() }
}
