#Requires -Version 7.2
[CmdletBinding(DefaultParameterSetName = 'Interactive')]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]*$')]
    [string]$TargetAzureDevOpsOrganizationName,

    [string]$TargetAzureDevOpsOrganizationID,

    [Parameter(Mandatory)][ValidateNotNullOrEmpty()]
    [string]$ReportOutputPath,

    [Parameter(Mandatory, ParameterSetName = 'Interactive')]
    [switch]$Interactive,

    [Parameter(Mandatory, ParameterSetName = 'Bearer')][ValidateNotNullOrEmpty()]
    [string]$AccessToken
)

$ErrorActionPreference = 'Stop'
$connect = @{ Organization = $TargetAzureDevOpsOrganizationName }
if ($TargetAzureDevOpsOrganizationID) { $connect.OrganizationId = $TargetAzureDevOpsOrganizationID }
if ($PSCmdlet.ParameterSetName -eq 'Interactive') {
    if (-not $Interactive) { throw 'Use -Interactive for Azure PowerShell authentication.' }
    if (-not (Get-Module -ListAvailable -Name Az.Accounts)) {
        throw 'Azure PowerShell requires Az.Accounts. Run the PSRule Local (Setup) launch profile first.'
    }
    $connect.Interactive = $true
    $connect.AuthProvider = 'AzurePowerShell'
    $connect.TokenType = 'ReadOnly'
} else {
    $connect.AccessToken = $AccessToken
}

Import-Module -Name DevOpsTools.AzureDevOps.PSRule -RequiredVersion 0.4.0 -ErrorAction Stop
$targetPath = Join-Path $ReportOutputPath 'targets'
$statusPath = Join-Path $ReportOutputPath 'collection-status.json'
$export = @{
    Organization           = $TargetAzureDevOpsOrganizationName
    OutputPath             = $targetPath
    CompletenessReportPath = $statusPath
}
if ($TargetAzureDevOpsOrganizationID) { $export.OrganizationId = $TargetAzureDevOpsOrganizationID }

DevOpsTools.AzureDevOps.PSRule\Connect-AzDevOps @connect
try {
    DevOpsTools.AzureDevOps.PSRule\Export-AzDevOpsOrganizationRuleData @export
} finally {
    DevOpsTools.AzureDevOps.PSRule\Disconnect-AzDevOps
}
$status = Get-Content -LiteralPath $statusPath -Raw | ConvertFrom-Json
Write-Host "Collection status: $($status.Status) ($statusPath)"
