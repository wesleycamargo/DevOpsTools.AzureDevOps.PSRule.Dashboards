$ErrorActionPreference = 'Stop'
if ((& id -un) -ne 'hermes') { throw 'Run this smoke test as hermes in the built image' }
foreach ($dependency in @(
    @{ Name = 'PSRule'; Version = '2.9.0' },
    @{ Name = 'DevOpsTools.AzureDevOps.PSRule'; Version = '0.4.0' }
)) {
    $systemModule = Get-Module -ListAvailable -Name $dependency.Name | Where-Object {
        $_.Version -eq [version]$dependency.Version -and
        $_.ModuleBase.StartsWith('/usr/local/share/powershell/Modules/', [StringComparison]::Ordinal)
    } | Select-Object -First 1
    if (-not $systemModule) { throw "Missing image module: $($dependency.Name) $($dependency.Version)" }
    Import-Module -Name $systemModule.Path -ErrorAction Stop
}
$null = Get-Command 'DevOpsTools.AzureDevOps.PSRule\Export-AzDevOpsOrganizationRuleData' -ErrorAction Stop
if (-not (Get-PSRule -Module DevOpsTools.AzureDevOps.PSRule -Name Azure.DevOps.Organization.GeneralOverview.DescriptionSet -Culture en)) {
    throw 'Replacement rules are not discoverable'
}
$accounts = Get-Module -ListAvailable -Name Az.Accounts | Where-Object {
    $_.Version -eq [version]'4.0.2' -and
    $_.ModuleBase.StartsWith('/usr/local/share/powershell/Modules/', [StringComparison]::Ordinal)
} | Select-Object -First 1
if (-not $accounts) { throw 'Missing image module: Az.Accounts 4.0.2' }
Import-Module -Name $accounts.Path -ErrorAction Stop
$null = Get-Command -Name Connect-AzAccount, Get-AzAccessToken -Module Az.Accounts -ErrorAction Stop
'PASS image Azure PowerShell provider'
'PASS pinned image modules and rule discovery as hermes'
