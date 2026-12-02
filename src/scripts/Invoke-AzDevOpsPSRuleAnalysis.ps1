#Requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$ReportOutputPath,
    [switch]$PassThru
)
$ErrorActionPreference = 'Stop'

$targetsPath = Join-Path $ReportOutputPath 'targets'
if (-not (Test-Path -LiteralPath $targetsPath -PathType Container)) {
    throw "PSRule targets directory not found: $targetsPath"
}
$inputs = @(Get-ChildItem -LiteralPath $targetsPath -File -Recurse |
    Where-Object { $_.Extension -in '.json', '.yaml', '.yml' })
if ($inputs.Count -eq 0) { throw "No supported target files in: $targetsPath" }

Import-Module -Name PSRule -RequiredVersion 2.9.0 -ErrorAction Stop
Import-Module -Name DevOpsTools.AzureDevOps.PSRule -RequiredVersion 0.4.0 -ErrorAction Stop
$resolved = (Resolve-Path -LiteralPath $ReportOutputPath).ProviderPath
$inputPaths = @(foreach ($inputFile in $inputs) {
    if ($inputFile.Extension -eq '.json') {
        try {
            $content = Get-Content -LiteralPath $inputFile.FullName -Raw
            if ([string]::IsNullOrWhiteSpace($content)) { throw 'Empty file.' }
            $null = ConvertFrom-Json -InputObject $content -ErrorAction Stop
        } catch {
            Write-Warning "Skipping invalid JSON target: $($inputFile.FullName)"
            continue
        }
    }
    $inputFile.FullName
})
if ($inputPaths.Count -eq 0) { throw "No valid PSRule targets in: $targetsPath" }

$results = @(Invoke-PSRule -Module DevOpsTools.AzureDevOps.PSRule `
    -InputPath $inputPaths -Format Detect -Culture en -ErrorAction Stop)
if ($results.Count -eq 0) { throw "No PSRule findings for: $targetsPath" }

$resultPath = Join-Path $resolved 'rule-results.json'
$report = @($results | Select-Object RuleName, TargetName, TargetType,
    @{ Name = 'Outcome'; Expression = { [string]$_.Outcome } }, Recommendation)
ConvertTo-Json -InputObject $report -Depth 5 | Set-Content -LiteralPath $resultPath -Encoding utf8
if ($PassThru) {
    $results
} else {
    Write-Output "Wrote $($results.Count) PSRule results to $resultPath"
}
