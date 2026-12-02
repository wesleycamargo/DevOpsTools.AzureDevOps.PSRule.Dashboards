#Requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$TargetAzureDevOpsOrganizationName,
    [Parameter(Mandatory)][string]$TargetAzureDevOpsOrganizationID,
    [Parameter(Mandatory)][string]$ReportOutputPath
)

$ErrorActionPreference = 'Stop'
$tenant = [guid]::Empty
if (-not [guid]::TryParse($env:tenantId, [ref]$tenant) -or
    -not $env:servicePrincipalId -or -not $env:servicePrincipalKey) {
    throw 'The export task requires the existing client-secret service connection (tenantId, servicePrincipalId, servicePrincipalKey).'
}

try {
    $response = Invoke-RestMethod -Uri "https://login.microsoftonline.com/$tenant/oauth2/v2.0/token" -Method Post -Body @{
        client_id     = $env:servicePrincipalId
        client_secret = $env:servicePrincipalKey
        grant_type    = 'client_credentials'
        scope         = '499b84ac-1321-427f-aa17-267ca6975798/.default'
    }
} catch {
    throw 'The pipeline service connection could not obtain an Azure DevOps access token.'
}
if ([string]::IsNullOrWhiteSpace($response.access_token)) { throw 'No Azure DevOps access token was returned.' }

& "$PSScriptRoot/Export-AzureDevOpsData.ps1" @PSBoundParameters -AccessToken $response.access_token
