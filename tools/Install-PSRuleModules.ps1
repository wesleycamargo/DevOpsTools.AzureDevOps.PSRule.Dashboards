#Requires -Version 7.2
[CmdletBinding()]
param([ValidateSet('CurrentUser', 'AllUsers')][string]$Scope = 'CurrentUser')
$ErrorActionPreference = 'Stop'
if (-not $IsLinux) { throw 'These installers target Linux PowerShell.' }
$dataHome = if ($env:XDG_DATA_HOME) { $env:XDG_DATA_HOME } else { Join-Path $HOME '.local/share' }
$moduleRoot = if ($Scope -eq 'AllUsers') { '/usr/local/share/powershell/Modules' } else { Join-Path $dataHome 'powershell/Modules' }
$name = 'DevOpsTools.AzureDevOps.PSRule'
$version = '0.4.0'
$moduleBase = Join-Path $moduleRoot "$name/$version"
$installed = Get-Module -ListAvailable -Name $name | Where-Object {
    $_.Version -eq [version]$version -and $_.ModuleBase -ceq $moduleBase
}
if ($installed) {
    "Already installed: $name $version ($Scope)"
    return
}
PowerShellGet\Install-Module -Name $name -RequiredVersion $version -Repository PSGallery -Scope $Scope -Force -ErrorAction Stop
"Installed: $name $version ($Scope)"
