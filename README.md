# Private Foundry + AKS + APIM + AFD — Progressive Security Demo

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com)

A **4-stage progressive network-security tightening** demonstration for an AI chat workload hosted in Azure AI Foundry. Each stage increases isolation from direct AKS access through to full AFD + private APIM production architecture.

> [!WARNING]
> This is an incomplete demo, not a production architecture. `azd up` provisions infrastructure only:
> it does not build or deploy the Kubernetes application. The checked-in `k8s/all-in-one.yaml` contains
> deployment-specific values and must not be used as-is. The classic Agents service retires March 31, 2027;
> migration to the current Foundry Agents service is still required. Identity, private connectivity and
> end-to-end routing need validation before this scenario is usable.

## Architecture

```
Intended stage 4:
Public User → Azure Front Door Premium → [Private Link] → APIM (Internal) → AKS LB (private) → .NET Chat App → [Private Endpoint] → Azure AI Foundry Chat Agent
```

Jump VM access: Bastion only (no public IP on VM).

## Demo Stages

| Stage | Mode          | How to trigger                          |
|-------|---------------|-----------------------------------------|
| 1     | Direct AKS LB | Connect to jump VM via Bastion          |
| 2     | APIM Public   | `APIM_MODE=External` (default)          |
| 3     | APIM Private  | `APIM_MODE=Internal` + `azd up`         |
| 4     | AFD + APIM    | `DEPLOY_AFD=true` + `azd up` + approve private link |

## Quick Start

### Prerequisites

- Azure CLI + `azd` CLI installed
- Azure subscription with sufficient quota for AKS, APIM Developer, AFD Premium

### Deploy

```bash
cd generated-scenarios/private-foundry-aks-apim-afd

azd env new demo
azd env set AZURE_LOCATION eastus2
export VM_ADMIN_PASSWORD='<strong password>'

# Stage 2 (APIM public) — default
azd up

# Stage 3 (APIM private)
azd env set APIM_MODE Internal
azd up

# Stage 4 (AFD + private APIM)
azd env set DEPLOY_AFD true
azd up
# Then approve AFD private link in Azure Portal → APIM → Networking
```

For PowerShell use `$env:VM_ADMIN_PASSWORD = Read-Host -MaskInput "VM administrator password"`.
Do not persist the password with `azd env set`; supply it in the shell for each `azd up`.

The APIM backend defaults to the non-routable placeholder `http://invalid.invalid`. After manually building
the application image, configuring workload identity and applying corrected Kubernetes manifests, get the
internal service IP from `kubectl -n chat-app get service chat-app`. Set
`azd env set AKS_BACKEND_URL http://<internal-service-ip>` and rerun `azd up` with the VM password.
Repeat if the service IP changes. This only configures the backend URL; it does not deploy the workload.
APIM and the application currently allow unauthenticated access, and APIM-to-AKS uses HTTP.
Deployments made with an earlier revision may retain its resource-group-scoped role assignments. Review
and remove obsolete assignments after verifying the new resource-scoped grants; redeployment does not
automatically delete the old grants.

### Tear Down

```bash
azd down --force --purge
```

> ⚠️ **Cost warning**: ~$800–900/month if left running. Always tear down after the demo.

## Resources Created

| Resource                 | Purpose                                   |
|--------------------------|-------------------------------------------|
| Azure AI Foundry Hub     | AI agent hosting (private)                |
| Azure AI Foundry Project | Chat agent project                        |
| Azure OpenAI             | gpt-4o model backend (classic hub-compatible, subject to retirement) |
| Private AKS Cluster      | .NET chat app runtime                     |
| Azure Container Registry | Private container image registry          |
| Azure Bastion (Standard) | Secure VM access without public IP        |
| Windows Jump VM          | Admin access to private resources         |
| APIM (Developer SKU)     | API gateway with VNet injection           |
| Azure Front Door Premium | Public edge with private link to APIM     |
| Key Vault                | Secrets storage (private endpoint)        |
| Log Analytics            | Centralized diagnostics                   |
| VNet (6 subnets)         | Network isolation per tier                |

## Scenario Artifacts

| File                          | Description                          |
|-------------------------------|--------------------------------------|
| `01-requirements.md`          | Functional and network requirements  |
| `02-architecture-assessment.md` | SKU recommendations and ADRs       |
| `08-demo-guide.md`            | Step-by-step demo script             |
| `infra/main.bicep`            | Root Bicep template                  |
| `infra/modules/`              | Modular Bicep (networking, AKS, APIM, AFD, Foundry, OpenAI, ...) |
| `k8s/`                        | Kubernetes manifests (deployment, service, serviceaccount) |
| `src/FoundryChat.Web/`        | .NET 10 Razor Pages chat web app     |
| `azure.yaml`                  | azd project definition               |
