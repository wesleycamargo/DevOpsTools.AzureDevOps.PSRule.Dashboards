#Requires -Version 7.2
[CmdletBinding()]
param(
    [ValidateSet('CurrentUser', 'AllUsers')][string]$Scope = 'CurrentUser',
    [switch]$IncludeAzAccounts
)
$ErrorActionPreference = 'Stop'
if (-not $IsLinux) { throw 'These installers target Linux PowerShell.' }
$dataHome = if ($env:XDG_DATA_HOME) { $env:XDG_DATA_HOME } else { Join-Path $HOME '.local/share' }
$moduleRoot = if ($Scope -eq 'AllUsers') { '/usr/local/share/powershell/Modules' } else { Join-Path $dataHome 'powershell/Modules' }
$dependencies = @(@{ Name = 'PSRule'; RequiredVersion = '2.9.0' })
if ($IncludeAzAccounts) {
    $dependencies += @{ Name = 'Az.Accounts'; RequiredVersion = '4.0.2' }
}
foreach ($dependency in $dependencies) {
    $name = $dependency.Name
    $version = $dependency.RequiredVersion
    $moduleBase = Join-Path $moduleRoot "$name/$version"
    $installed = Get-Module -ListAvailable -Name $name | Where-Object {
        $_.Version -eq [version]$version -and $_.ModuleBase -ceq $moduleBase
    }
    if ($installed) {
        "Already installed: $name $version ($Scope)"
        continue
    }
    PowerShellGet\Install-Module @dependency -Repository PSGallery -Scope $Scope -Force -ErrorAction Stop
    "Installed: $name $version ($Scope)"
}
