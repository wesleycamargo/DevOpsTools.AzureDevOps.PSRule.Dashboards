# syntax=docker/dockerfile:1
FROM ghcr.io/wesleycamargo/devcontainer-template/ai-hermes-devbox-image:latest AS base

FROM base AS psrule-dependencies
USER root
COPY tools/Install-PSRuleDependencies.ps1 /tmp/Install-PSRuleDependencies.ps1
COPY tools/Install-PSRuleModules.ps1 /tmp/Install-PSRuleModules.ps1
RUN ["pwsh", "-NoLogo", "-NoProfile", "-NonInteractive", "-File", "/tmp/Install-PSRuleDependencies.ps1", "-Scope", "AllUsers", "-IncludeAzAccounts"]
RUN ["pwsh", "-NoLogo", "-NoProfile", "-NonInteractive", "-File", "/tmp/Install-PSRuleModules.ps1", "-Scope", "AllUsers"]

FROM base
COPY --from=psrule-dependencies /usr/local/share/powershell/Modules/ /usr/local/share/powershell/Modules/
