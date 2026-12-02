#Requires -Version 7.2
[CmdletBinding()]
param([switch]$IncludeAzAccounts)

$ErrorActionPreference = 'Stop'
& "$PSScriptRoot/Install-PSRuleDependencies.ps1" -Scope CurrentUser -IncludeAzAccounts:$IncludeAzAccounts
& "$PSScriptRoot/Install-PSRuleModules.ps1" -Scope CurrentUser
