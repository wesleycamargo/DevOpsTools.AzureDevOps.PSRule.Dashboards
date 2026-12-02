[CmdletBinding()]
param([ValidateSet('Runtime', 'Cleanup', 'Docs', 'All')][string]$Phase = 'All')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
function Read-RepoFile([string]$Path) {
   Get-Content -LiteralPath (Join-Path $root $Path) -Raw
}
function Expect([bool]$Condition, [string]$Message) {
   if (-not $Condition) { throw $Message }
}
$module = 'DevOpsTools.AzureDevOps.PSRule'
$escaped = [regex]::Escape($module)
$legacy = [regex]::Escape('PSRule.Rules.AzureDevOps')
$pipeline = Read-RepoFile 'azure-pipelines/azure-pipelines.yml'
if ($Phase -in 'Runtime', 'All') {
   Expect ($pipeline -match "(?m)^\s*Install-Module -Name $escaped -RequiredVersion 0\.4\.0 -Repository PSGallery -Scope CurrentUser -Force -ErrorAction Stop\s*$") 'Expected pinned PSGallery rules-module install'
   Expect ($pipeline -notmatch 'Initialize-ArtifactFeed|azureDevOpsArtifact|Get-InstalledPSResource|SecretStore|SecretManagement') 'Pipeline still relies on private-feed setup'
   $export = Read-RepoFile 'src/scripts/Export-AzureDevOpsData.ps1'
   Expect ($export -match "Import-Module -Name $escaped -ErrorAction Stop") 'Exporter does not import the replacement'
   $analysis = Read-RepoFile 'src/scripts/Invoke-AzDevOpsPSRuleAnalysis.ps1'
   Expect ($analysis -match "(?m)^\s*Module\s*= '$escaped'\s*$") 'Assert-PSRule does not select the replacement'
   Expect ($analysis -match "(?m)^\s*Module\s*= @\('$escaped', 'PSRule\.Monitor'\)\s*$") 'Invoke-PSRule does not select the replacement and monitoring module'
   Expect ($analysis -match '\$targetsPath = Join-Path -Path \$ReportOutputPath -ChildPath ''targets''') 'Analysis must scope discovery to targets/'
   Expect ($analysis -match '(?m)^\s*LiteralPath\s*= \$targetsPath\s*$') 'Target discovery must use the targets directory'
   Expect (([regex]::Matches($analysis, '(?m)^\s*InputPath\s*= \$validJsonFiles\s*$')).Count -eq 2) 'Both PSRule calls must receive exact validated paths'
   Expect ($analysis -notmatch '\$jsonFilesGlob') 'A wildcard can reintroduce rejected JSON'
   foreach ($path in @('src/scripts/Export-AzureDevOpsData.ps1', 'src/scripts/Invoke-AzDevOpsPSRuleAnalysis.ps1')) {
       $tokens = $errors = $null
       $null = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $path), [ref]$tokens, [ref]$errors)
       Expect (-not $errors) "$path has PowerShell parse errors: $errors"
   }
   Expect ("$pipeline`n$export`n$analysis" -notmatch $legacy) 'A runtime file still names the former module'
   'PASS runtime configuration'
}
if ($Phase -in 'Cleanup', 'All') {
   Expect (-not (Test-Path -LiteralPath (Join-Path $root 'src/scripts/Initialize-ArtifactFeed.ps1'))) 'Obsolete feed installer is still present'
   foreach ($path in @('src/bicep/main.bicep', 'src/bicep/.config/main.bicepparam')) {
       Expect ((Read-RepoFile $path) -notmatch 'azureDevOpsArtifact|AZDO_ARTIFACT_') "$path still declares private-feed settings"
   }
   'PASS private-feed cleanup'
}
if ($Phase -in 'Docs', 'All') {
   foreach ($path in @('README.md', '.github/ISSUE_TEMPLATE/1-bug-report.md', 'src/bicep/modules/azdo-main.bicep')) {
       $text = Read-RepoFile $path
       Expect ($text -match $escaped) "$path must name the replacement"
       Expect ($text -notmatch $legacy) "$path still names the former module"
   }
   $readme = Read-RepoFile 'README.md'
   Expect ($readme -match 'azure-pipelines/azure-pipelines\.yml' -and $readme -notmatch 'psrule-azdo-loganalytics\.yaml') 'README must point to the real pipeline YAML'
   'PASS documentation references'
}
