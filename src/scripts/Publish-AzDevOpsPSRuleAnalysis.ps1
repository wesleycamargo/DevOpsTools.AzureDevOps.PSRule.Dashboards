#Requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$ReportOutputPath,
    [ValidateNotNullOrEmpty()][string]$LogAnalyticsWorkspaceId = $env:PSRULE_LOG_ANALYTICS_WORKSPACE_ID,
    [ValidateNotNullOrEmpty()][string]$LogAnalyticsSharedKey = $env:PSRULE_LOG_ANALYTICS_SHARED_KEY
)

$ErrorActionPreference = 'Stop'
if (-not $LogAnalyticsWorkspaceId -or -not $LogAnalyticsSharedKey) {
    throw 'Log Analytics workspace ID and shared key are required to publish PSRule results.'
}
$results = @(& "$PSScriptRoot/Invoke-AzDevOpsPSRuleAnalysis.ps1" -ReportOutputPath $ReportOutputPath -PassThru)
Write-Host "Generated $($results.Count) PSRule results."
Import-Module -Name PSRule.Monitor -ErrorAction Stop
$results | Send-PSRuleMonitorRecord -WorkspaceId $LogAnalyticsWorkspaceId -SharedKey $LogAnalyticsSharedKey -LogName PSRule -ErrorAction Stop
Write-Host 'Results successfully sent to Log Analytics.'
