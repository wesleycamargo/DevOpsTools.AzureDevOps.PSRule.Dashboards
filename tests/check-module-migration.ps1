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
   foreach ($installer in 'Install-PSRuleDependencies.ps1', 'Install-PSRuleModules.ps1') {
       $anchored = [regex]::Escape("& '`$(Build.SourcesDirectory)/tools/$installer' -Scope CurrentUser")
       Expect ($pipeline -match $anchored) "Pipeline must reuse $installer"
   }
   $moduleInstaller = Read-RepoFile 'tools/Install-PSRuleModules.ps1'
   Expect ($moduleInstaller -match "\`$name = '$escaped'" -and $moduleInstaller -match "\`$version = '0\.4\.0'") 'Expected pinned PSGallery rules-module install'
   Expect ($pipeline -notmatch 'Initialize-ArtifactFeed|azureDevOpsArtifact|Get-InstalledPSResource|SecretStore|SecretManagement') 'Pipeline still relies on private-feed setup'
   $export = Read-RepoFile 'src/scripts/Export-AzureDevOpsData.ps1'
   $analysis = Read-RepoFile 'src/scripts/Invoke-AzDevOpsPSRuleAnalysis.ps1'
   $pipelineAuth = Read-RepoFile 'src/scripts/Export-AzureDevOpsPipelineData.ps1'
   $publisher = Read-RepoFile 'src/scripts/Publish-AzDevOpsPSRuleAnalysis.ps1'
   $local = Read-RepoFile 'src/scripts/Invoke-LocalAzDevOpsPSRule.ps1'
   Expect ($export -match "Import-Module -Name $escaped -RequiredVersion 0\.4\.0" -and $export -match 'OutputPath\s*= \$targetPath') 'Shared exporter must use the pinned replacement and write to targets/'
   Expect ($pipelineAuth -match 'Export-AzureDevOpsData\.ps1" @PSBoundParameters -AccessToken') 'Pipeline authentication must delegate to the shared exporter'
   Expect ($local -match 'Export-AzureDevOpsData\.ps1' -and $local -match 'Invoke-AzDevOpsPSRuleAnalysis\.ps1') 'Local launcher must use the shared export and analysis scripts'
   Expect ($analysis -match "Invoke-PSRule -Module $escaped" -and $analysis -notmatch 'PSRule\.Monitor|Send-PSRuleMonitorRecord') 'Only the publishing adapter may use monitoring'
   Expect ($analysis -match '-InputPath \$inputPaths' -and $analysis -match '\$targetsPath = Join-Path \$ReportOutputPath ''targets''') 'Analysis must pass explicit paths scoped to targets/'
   Expect ($publisher -match 'Invoke-AzDevOpsPSRuleAnalysis\.ps1" -ReportOutputPath \$ReportOutputPath -PassThru' -and $publisher -match 'Send-PSRuleMonitorRecord') 'Publishing must use native records from the shared analyzer'
   foreach ($path in @('Export-AzureDevOpsData.ps1', 'Export-AzureDevOpsPipelineData.ps1', 'Invoke-AzDevOpsPSRuleAnalysis.ps1', 'Invoke-LocalAzDevOpsPSRule.ps1', 'Publish-AzDevOpsPSRuleAnalysis.ps1')) {
       $tokens = $errors = $null
       $null = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root "src/scripts/$path"), [ref]$tokens, [ref]$errors)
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
