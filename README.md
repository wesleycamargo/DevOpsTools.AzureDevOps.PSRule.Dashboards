# DevOpsTools.AzureDevOps.PSRule Azure Monitor Workbooks

## Overview

This repository contains an Azure Monitor Workbooks deployment
written in [Bicep](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
for analyzing [DevOpsTools.AzureDevOps.PSRule](https://www.powershellgallery.com/packages/DevOpsTools.AzureDevOps.PSRule/0.4.0)
results captured to an Azure Log Analytics workspace. Azure Pipelines and GitHub Actions
yaml templates are included to setup a daily analysis of Azure DevOps Organizations with
PSRule. The analysis will loop through all projects in the organization and capture
the results.

[![Demo video on YouTube](https://img.youtube.com/vi/bcF7mf3MlbQ/0.jpg)](https://www.youtube.com/watch?v=bcF7mf3MlbQ)

## Getting Started

The following steps will guide you through deploying the log analytics workspace and
workbooks to your Azure subscription.

### Prerequisites

- [Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli?view=azure-cli-latest) version 2.20.0 or later.
- Local copy of this repository. Use `git clone` to download and maintain a local copy of this repo.

### Deployment

The following steps will guide you through deploying the log analytics workspace,
workbooks and a keyvault to your Azure subscription. In your local copy of this
repository, run the following command to create a new resource group:

```powershell
# Set the location to deploy to
$location = 'westeurope'
# Set the resource group name
$resourceGroupName = 'rg-psrule-azuredevops-weu'
# Create the resource group in the specified location
az group create --name $resourceGroupName --location $location
```

Next, run the following command to deploy the log analytics workspace and workbooks:

```powershell
az deployment group create `
    --resource-group $resourceGroupName `
    --template-file .\src\bicep\main.bicep `
    --query properties.outputs `
    -p azDoOrganization='contoso' `
    -p azDoPAT='xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'
```

The deployment will take approximately 5 minutes to complete. After the deployment
has completed, there will be a log analytics workspace with workbooks and a key vault
available in the resource group. The key vault will contain the necessary secrets
to run the analysis with PSRule from an Azure Pipeline.

### Azure Pipelines

The following steps will guide you through setting up a daily analysis of Azure DevOps projects
with PSRule using Azure Pipelines.

The pipeline installs `DevOpsTools.AzureDevOps.PSRule` 0.4.0 from PowerShell Gallery; no Azure Artifacts feed or feed PAT is required. The Azure DevOps service connection and Log Analytics credentials are still required. The `AzureDevOpsRawData` artifact contains rule inputs under `targets/` and collection status in `collection-status.json`.

#### Create a repository in Azure DevOps

Create a new repository in Azure DevOps to store the pipeline definition. To create a new
repository, follow the steps in [Create a repo](https://docs.microsoft.com/en-us/azure/devops/repos/git/create-new-repo?view=azure-devops&tabs=browser).
After creating the repository, clone it to your local machine and add the following files
to the root of the repository:

- `azure-pipelines/azure-pipelines.yml`

#### Add the Key Vault as a Variable Group in Azure DevOps

Add the key vault as a variable group in Azure DevOps to allow the pipeline to access the
secrets. The key vault can be found in the resource group specified in the deployment.
To add the key vault as a variable group, follow the steps in [Create a variable group](https://docs.microsoft.com/en-us/azure/devops/pipelines/library/variable-groups?view=azure-devops&tabs=yaml#create-a-variable-group).
When prompted to select a source, select `Azure Key Vault` and select the key vault created
in the previous step. Name the variable group `azdo-psrule-run` and select `Allow access to all pipelines`.

#### Create the pipeline

Create a new pipeline in Azure DevOps to run the PSRule analysis. To create a new pipeline,
follow the steps in [Create your first pipeline](https://docs.microsoft.com/en-us/azure/devops/pipelines/create-first-pipeline?view=azure-devops&tabs=java%2Cyaml%2Cbrowser%2Ctfs-2018-2).
When prompted to select a template, select `Existing Azure Pipelines YAML file` and
select the `azure-pipelines/azure-pipelines.yml` file from the repository.

#### Run the pipeline

Run the pipeline to verify the setup. The pipeline will run for approximately 2 to 5 minutes depending on the size of the Azure DevOps project. Do not run the pipeline more
than once a day as the workbook is designed to analyze a single day of data.

**Note:** When running the pipeline for the first time, it will take up to 15 minutes
for data to appear in the workbook.

#### Check the workbook

After the pipeline has completed, check the workbook in the log analytics workspace.
The main workbook is named `Azure DevOps Main` and is available in the `Workbooks` section
of the log analytics workspace. The workbook will show the results of the last run in 24
hour intervals.

## Local export and analysis (no publishing)

With the local Dev Containers configuration, run **Dev Containers: Rebuild Container** from the VS Code Command Palette. At build time, the Dockerfile runs `tools/Install-PSRuleDependencies.ps1` and `tools/Install-PSRuleModules.ps1` to install PSRule 2.9.0, DevOpsTools.AzureDevOps.PSRule 0.4.0, and Az.Accounts 4.0.2 into the image. No modules are installed at container startup. From the repository root in the reopened container, verify:

```powershell
pwsh -NoLogo -NoProfile -NonInteractive -File tests/check-local-psrule-image.ps1
```

A rebuilt devcontainer already has `Az.Accounts` for fresh exports; no extra build argument or manual installation is needed. If you cannot rebuild an existing container, use **PowerShell: PSRule Local (Setup)** to install the same prerequisites for the current user.

Select **PowerShell: PSRule Local (Export + Analyze)** and press **F5**. Enter the Azure DevOps organization name (not the URL) and sign in to Microsoft Entra through Azure PowerShell if prompted. The export directory is created automatically. No PAT or Azure CLI is required. The same workflow can be started from the PowerShell terminal at the repo root:

```powershell
./src/scripts/Invoke-LocalAzDevOpsPSRule.ps1 -Organization contoso
```

The export reads Azure DevOps and writes `targets/`, `collection-status.json`, and `rule-results.json` beneath a new directory in `.local/azdo-psrule/`. Check the reported collection status for skipped collectors or missing evidence.

To analyze an existing export without signing in, pass the run root directly (replace the example path with your export):

```powershell
./src/scripts/Invoke-AzDevOpsPSRuleAnalysis.ps1 -ReportOutputPath './outputs'
```

Pass the run root containing a non-empty `targets/` subdirectory, not the subdirectory itself. The result remains local; there is no Log Analytics, artifact upload, service connection, or Azure deployment. `.local/` is Git-ignored; do not copy, commit, or share these potentially sensitive exports.

### What local runs and the pipeline share

Both call `Export-AzureDevOpsData.ps1` and `Invoke-AzDevOpsPSRuleAnalysis.ps1`. The export layout and rule evaluation are the same in both environments. Locally, sign-in uses Azure PowerShell and nothing is published. In Azure Pipelines, `Export-AzureDevOpsPipelineData.ps1` obtains the service connection token and `Publish-AzDevOpsPSRuleAnalysis.ps1` publishes the native rule records to Log Analytics. The pipeline also uses the same two PowerShell installer scripts as the devcontainer.

## References and acknowledgements

- [PSRule](https://microsoft.github.io/PSRule) by [@BernieWhite](https://github.com/BernieWhite)
- [PSRule.Monitor](https://github.com/microsoft/PSRule.Monitor) by [@BernieWhite](https://github.com/BernieWhite)
- [DevOpsTools.AzureDevOps.PSRule](https://github.com/wesleycamargo/DevOpsTools.AzureDevOps.PSRule) by Wesley Camargo, based on the original work by [Roderick Bant](https://github.com/webtonize).
