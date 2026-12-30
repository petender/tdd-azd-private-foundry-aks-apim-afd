# Private Foundry + AKS + APIM + AFD — Progressive Security Demo

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com)

A **4-stage progressive network-security tightening** demonstration for an AI chat workload hosted in Azure AI Foundry. Each stage increases isolation from direct AKS access through to full AFD + private APIM production architecture.

> [!WARNING]
> This is a demo, not a production architecture. The chat app and API allow anonymous access, and
> APIM-to-AKS traffic uses HTTP.

## Architecture

```
Stage 3: VNet client → APIM (Internal) → AKS LB (private) → .NET Chat App → [Private Endpoint] → Foundry Agent
Stage 4: Public user → Front Door Premium → APIM (public gateway, Front Door only) → AKS LB (private) → ...
```

### Demo simplification: Front Door to APIM is not private

The classic APIM Developer tier cannot combine VNet injection with an inbound private endpoint, so this
demo does **not** use Front Door Private Link. In stage 4 APIM is switched to `External` mode and access is
restricted to this Front Door profile (NSG service tag `AzureFrontDoor.Backend` plus an `X-Azure-FDID` check).

**For production, use full private connectivity:** an APIM Standard v2 (or Premium v2) instance with a
private endpoint as the Front Door Premium Private Link origin, plus VNet integration for backend traffic.
See [Set up a private endpoint for API Management](https://learn.microsoft.com/azure/api-management/private-endpoint).
This is left out only to keep the demo affordable and simple.

Jump VM access: Bastion only (no public IP on VM).

## Demo Stages

| Stage | Mode          | How to trigger                          |
|-------|---------------|-----------------------------------------|
| 1     | Direct AKS LB | Connect to jump VM via Bastion          |
| 2     | APIM Public   | `APIM_MODE=External` (default)          |
| 3     | APIM Private  | `APIM_MODE=Internal` + `azd up`         |
| 4     | AFD + APIM    | `DEPLOY_AFD=true` + `azd up` (APIM returns to External, Front Door only) |

## Quick Start

### Prerequisites

- Azure CLI, `azd` and PowerShell 7 (`pwsh`)
- Owner (or Contributor + User Access Administrator) on the subscription
- Quota for AKS, APIM Developer, AFD Premium and `gpt-5.4-mini` GlobalStandard

### Deploy

```bash
az login
azd auth login
azd env new demo
azd env set AZURE_LOCATION eastus2
export VM_ADMIN_PASSWORD='<strong password>'

# Stage 2 (APIM public) — default
azd up

# Stage 3 (APIM private)
azd env set APIM_MODE Internal
azd up

# Stage 4 (AFD + APIM)
azd env set DEPLOY_AFD true
azd up
```

For PowerShell use `$env:VM_ADMIN_PASSWORD = Read-Host -MaskInput "VM administrator password"`.
Do not persist the password with `azd env set`; supply it in the shell for each `azd up`.
APIM network mode changes can take 45 minutes or more.

After provisioning, `scripts/Deploy-Workload.ps1` (an azd `postprovision` hook) builds the image with ACR Tasks,
then applies the manifests to the private cluster with `az aks command invoke`. ACR public access is enabled
only for the build and disabled again afterwards. If `azd` reports no infrastructure changes and skips the
hook, run `azd hooks run postprovision`.

The service uses the fixed internal IP `10.0.9.10`, which is the default APIM backend.

Turning `DEPLOY_AFD` off again does not remove Front Door or the APIM `X-Azure-FDID` policy
(incremental deployment); use `azd down` and redeploy.

Upgrading a deployment made from an earlier revision is not supported: run `azd down --force --purge` first.

### Tear Down

```bash
azd down --force --purge
```

> ⚠️ **Cost warning**: ~$800–900/month if left running. Always tear down after the demo.

## Resources Created

| Resource                 | Purpose                                   |
|--------------------------|-------------------------------------------|
| Microsoft Foundry resource + project | Prompt agent hosting (private endpoint) |
| Model deployment         | gpt-5.4-mini                              |
| Private AKS Cluster      | .NET chat app runtime                     |
| Azure Container Registry | Private container image registry          |
| Azure Bastion (Standard) | Secure VM access without public IP        |
| Windows Jump VM          | Admin access to private resources         |
| APIM (Developer SKU)     | API gateway with VNet injection           |
| Azure Front Door Premium | Public edge; only allowed path to APIM in stage 4 |
| Key Vault                | Secrets storage (private endpoint)        |
| Log Analytics            | Centralized diagnostics                   |
| VNet (6 subnets)         | Network isolation per tier                |

## Scenario Artifacts

| File                          | Description                          |
|-------------------------------|--------------------------------------|
| `demoguide/demoguide.md`      | Step-by-step demo script             |
| `infra/main.bicep`            | Root Bicep template                  |
| `infra/modules/`              | Modular Bicep (networking, AKS, APIM, AFD, Foundry, ...) |
| `scripts/Deploy-Workload.ps1` | Builds and deploys the chat app      |
| `k8s/`                        | Kubernetes manifest templates        |
| `src/FoundryChat.Web/`        | .NET 10 Razor Pages chat web app     |
| `azure.yaml`                  | azd project definition               |
