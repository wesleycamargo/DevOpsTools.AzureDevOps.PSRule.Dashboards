#Requires -Version 7.2
[CmdletBinding(DefaultParameterSetName = 'Export')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Export', HelpMessage = 'Azure DevOps organization name (not the URL)')]
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]*$')]
    [string]$Organization,

    [Parameter(Mandatory, ParameterSetName = 'Analyze')]
    [ValidateNotNullOrEmpty()]
    [string]$ReportOutputPath
)

$ErrorActionPreference = 'Stop'
if ($PSCmdlet.ParameterSetName -eq 'Export') {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $ReportOutputPath = Join-Path $root ('.local/azdo-psrule/' + [guid]::NewGuid().ToString('N'))
    & "$PSScriptRoot/Export-AzureDevOpsData.ps1" -TargetAzureDevOpsOrganizationName $Organization `
        -ReportOutputPath $ReportOutputPath -Interactive
}

& "$PSScriptRoot/Invoke-AzDevOpsPSRuleAnalysis.ps1" -ReportOutputPath $ReportOutputPath
