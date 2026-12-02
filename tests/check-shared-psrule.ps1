#Requires -Version 7.2
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$scripts = Join-Path $root 'src/scripts'
$shared = Join-Path $scripts 'Invoke-AzDevOpsPSRuleAnalysis.ps1'
$exporter = Join-Path $scripts 'Export-AzureDevOpsData.ps1'
$local = Join-Path $scripts 'Invoke-LocalAzDevOpsPSRule.ps1'
if (-not (Get-Command $shared).Parameters.ContainsKey('PassThru')) {
    throw 'Shared analyzer must be callable without publishing credentials and return native records on request.'
}
$localCommand = Get-Command $local
$defaultSet = $localCommand.ParameterSets | Where-Object IsDefault
if (-not ($defaultSet.Parameters | Where-Object { $_.Name -eq 'Organization' -and $_.IsMandatory }) -or
    $defaultSet.Parameters.Name -contains 'ReportOutputPath') {
    throw 'Fresh local runs must prompt only for the organization and choose their own export path.'
}
try {
    & $local -Organization 'https://dev.azure.com/invalid-for-name'
    throw 'A URL must be rejected before attempting authentication.'
} catch {
    if ($_.FullyQualifiedErrorId -notlike 'ParameterArgumentValidationError*') { throw }
}
$run = Join-Path ([IO.Path]::GetTempPath()) ('psrule-shared-' + [guid]::NewGuid().ToString('N'))
try {
    $null = New-Item -ItemType Directory -Path $run
    try {
        & $shared -ReportOutputPath $run
        throw 'Expected an error for a missing targets directory.'
    } catch {
        if ($_.Exception.Message -notlike 'PSRule targets directory not found:*') { throw }
    }
    $targets = Join-Path $run 'targets/nested'
    $null = New-Item -ItemType Directory -Path $targets -Force
    try {
        & $shared -ReportOutputPath $run
        throw 'Expected an error for an empty targets directory.'
    } catch {
        if ($_.Exception.Message -notlike 'No supported target files in:*') { throw }
    }
    @{ ObjectType = 'Azure.DevOps.Organization.GeneralOverview'; ObjectName = 'OutsideTargets' } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $run 'collection-status.json')
    @'
ObjectType: Azure.DevOps.Organization.GeneralOverview
ObjectName: SyntheticYamlOverview
description: Synthetic YAML input
'@ | Set-Content -LiteralPath (Join-Path $targets 'overview.yaml')
    @{
        ObjectType = 'Azure.DevOps.Organization.GeneralOverview'
        ObjectName = 'SharedRunnerFixture'
        description = 'Synthetic input'
        id = '{"organization":"test-org","resourceName":"Overview"}'
    } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $targets 'overview.json')
    '{invalid JSON' | Set-Content -LiteralPath (Join-Path $targets 'invalid.json')
    $records = @(& $shared -ReportOutputPath $run -PassThru -WarningVariable skipped)
    if (-not ($skipped -match 'Skipping invalid JSON target')) { throw 'Malformed JSON must be skipped with a warning.' }
    $finding = $records | Where-Object { $_.RuleName -eq 'Azure.DevOps.Organization.GeneralOverview.DescriptionSet' -and $_.TargetName -like '*SharedRunnerFixture' -and $_.Outcome -in 'Pass', 'Fail' } | Select-Object -First 1
    if (-not $finding -or -not $finding.RunId -or ($finding.Field['id'] | ConvertFrom-Json).organization -ne 'test-org') {
        throw 'Pipeline must receive native findings with the run and resource IDs expected by dashboards.'
    }
    if (-not ($records | Where-Object { $_.RuleName -eq 'Azure.DevOps.Organization.GeneralOverview.DescriptionSet' -and $_.TargetName -like '*SyntheticYamlOverview' })) {
        throw 'Expected a real rule finding for the nested YAML target.'
    }
    if ($records | Where-Object TargetName -like '*OutsideTargets') { throw 'Root metadata must not be evaluated.' }
    'PASS file-only analysis, target isolation, and missing/empty input handling'
    $path = Join-Path $run 'rule-results.json'
    $before = Get-Content -LiteralPath $path -Raw
    $null = & $local -ReportOutputPath $run
    if ($before -cne (Get-Content -LiteralPath $path -Raw)) { throw 'Local and pipeline analysis reports differ.' }
    'PASS identical local and pipeline results; native fields preserved'

    if ('Interactive' -notin (Get-Command $exporter).ParameterSets.Name -or 'Bearer' -notin (Get-Command $exporter).ParameterSets.Name) {
        throw 'Shared exporter must support interactive Azure PowerShell and a pipeline bearer token.'
    }
    $pipeline = Get-Content -LiteralPath (Join-Path $root 'azure-pipelines/azure-pipelines.yml') -Raw
    if ($pipeline -notmatch 'Export-AzureDevOpsPipelineData\.ps1' -or $pipeline -notmatch 'Publish-AzDevOpsPSRuleAnalysis\.ps1') {
        throw 'Pipeline must use the authentication and publishing adapters.'
    }
    'PASS local and pipeline entry-point wiring'
} finally {
    if (Test-Path -LiteralPath $run) { Remove-Item -LiteralPath $run -Recurse -Force }
}
