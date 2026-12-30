# Demo Guide - private-foundry-aks-apim-afd

📑 Demo Guide Contents

---

### private-foundry-aks-apim-afd - demo scenario

<div style="background: lightgreen;
            font-size: 14px;
            color: black;
            padding: 5px;
            border: 1px solid lightgray;
            margin: 5px;">

**Note:** Below demo steps should be used **as a guideline** for doing your own demos.

</div>

---

### 1. What Resources are getting deployed

This scenario demonstrates progressive hardening from internal AKS access to private APIM and a Front Door edge.
The deployed stack includes private AKS, APIM, jump VM and Bastion, a private Microsoft Foundry resource, and ACR/Key Vault.

> **Demo simplification:** Front Door reaches APIM over its **public** gateway (restricted to this Front Door
> profile), not over Private Link, because the classic APIM Developer tier cannot combine VNet injection with a
> private endpoint. This is only for the demo. **For production, use APIM Standard v2 / Premium v2 with a private
> endpoint as the Front Door Private Link origin (and VNet integration) for full private connectivity** — see
> [the APIM private endpoint guidance](https://learn.microsoft.com/azure/api-management/private-endpoint).

- rg-pfaaa-demo - Azure Resource Group.
- aks-pfaaa-demo - private AKS cluster.
- apim-pfaaa-demo-&lt;suffix&gt; - API Management.
- vm-jump-demo and bas-pfaaa-demo - private admin access path.
- aif-pfaaa-demo-&lt;suffix&gt; and proj-pfaaa-demo - Foundry resource/project with gpt-5.4-mini.
- pe-aif-pfaaa-demo-&lt;suffix&gt; - Foundry private endpoint.
- ACR and Key Vault with private endpoints.

(Screenshots below come from an earlier revision; resource names differ.)

<img src="images/resource-group-overview.png" alt="Resource group overview in Azure Portal" style="width:70%;" />
<br></br>

<img src="images/deployment-history.png" alt="Deployment history in Azure Portal" style="width:70%;" />
<br></br>

<img src="images/network-topology.png" alt="Virtual network topology view" style="width:70%;" />
<br></br>

<img src="images/aks-overview.png" alt="AKS cluster overview" style="width:70%;" />
<br></br>

### 2. What can I demo from this scenario after deployment

Pre-demo checklist:

- PASS: `az group show --name rg-pfaaa-demo --output table`
- PASS: `az aks show --name aks-pfaaa-demo --resource-group rg-pfaaa-demo --query provisioningState -o tsv`
- PASS: `az apim list --resource-group rg-pfaaa-demo --query "[0].provisioningState" -o tsv`
- PASS: `az vm show --name vm-jump-demo --resource-group rg-pfaaa-demo --query provisioningState -o tsv`
- PASS: `az aks command invoke -g rg-pfaaa-demo -n aks-pfaaa-demo -c "kubectl -n chat-app get pods,svc"`

Demo flow (Technical, 30 minutes):

1. (4 min) Show RG and explain stage-based security progression.
2. (5 min) Show VNet/subnets, private endpoints, and NSG posture.
3. (5 min) Show private AKS and workload identity pattern.
4. (5 min) Show APIM external vs internal mode, then Front Door (`azd env get-value afdEndpointUrl`, append `/chat/`). Explain the demo simplification above and the production Standard v2 private-endpoint design.
5. (5 min) Show the Foundry private endpoint, project and `foundry-chat-agent`.
6. (3 min) Show Bastion + jump VM operational access model.
7. (3 min) Show monitoring workspace and key diagnostics entry points.

Contingency playbook:

- AKS service path unavailable:
  - Diagnose: `az aks command invoke -g rg-pfaaa-demo -n aks-pfaaa-demo -c "kubectl get pods,svc -A"`
  - Recover: restart failing deployment or service.
- APIM routing failure:
  - Diagnose: backend/health and APIM trace.
  - Recover: validate backend target and policy settings.
- Foundry/OpenAI private endpoint issue:
  - Diagnose: PE provisioning state and private DNS links.
  - Recover: verify DNS zone link and PE connection approval.

<img src="images/apim-overview.png" alt="API Management overview" style="width:70%;" />
<br></br>

<img src="images/foundry-overview.png" alt="Azure OpenAI/Foundry overview" style="width:70%;" />
<br></br>

---


