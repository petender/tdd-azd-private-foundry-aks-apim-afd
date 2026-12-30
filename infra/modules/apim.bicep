// APIM Developer SKU with VNet injection
// apimMode = 'External' → public inbound (Stage 2)
// apimMode = 'Internal' → VNet-only inbound (Stage 3+)

param name string
param location string
param tags object
@allowed(['External', 'Internal'])
param virtualNetworkType string = 'External'
param apimSubnetId string
param vnetId string
param logAnalyticsWorkspaceName string
param backendUrl string

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = {
  name: logAnalyticsWorkspaceName
}

resource apim 'Microsoft.ApiManagement/service@2024-05-01' = {
  name: name
  location: location
  tags: tags
  sku: {
    name: 'Developer'
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publisherEmail: 'admin@contoso.com'
    publisherName: 'Contoso Demo'
    virtualNetworkType: virtualNetworkType
    virtualNetworkConfiguration: {
      subnetResourceId: apimSubnetId
    }
    customProperties: {
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Protocols.Tls10': 'false'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Protocols.Tls11': 'false'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Protocols.Ssl30': 'false'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Backend.Protocols.Tls10': 'false'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Backend.Protocols.Tls11': 'false'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Backend.Protocols.Ssl30': 'false'
    }
  }
}

// ── Backend pointing to AKS Internal LB ──────────────────────────────────
// The AKS Internal LB address is supplied after the Kubernetes service exists.

// ── Private DNS zone for APIM Internal gateway hostname ──────────────────

// Only in Internal mode: an empty linked zone would break public resolution of *.azure-api.net.
resource apimDns 'Microsoft.Network/privateDnsZones@2020-06-01' = if (virtualNetworkType == 'Internal') {
  name: 'azure-api.net'
  location: 'global'
  tags: tags
}

resource apimDnsLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = if (virtualNetworkType == 'Internal') {
  parent: apimDns
  name: 'link-apim-${name}'
  location: 'global'
  properties: {
    virtualNetwork: { id: vnetId }
    registrationEnabled: false
  }
}

resource apimGatewayRecord 'Microsoft.Network/privateDnsZones/A@2020-06-01' = if (virtualNetworkType == 'Internal') {
  parent: apimDns
  name: name
  properties: {
    ttl: 300
    aRecords: [
      { ipv4Address: apim.properties.privateIPAddresses[0] }
    ]
  }
}

// ── Backend pointing to AKS Internal LB ──────────────────────────────────

resource apimBackend 'Microsoft.ApiManagement/service/backends@2024-05-01' = {
  parent: apim
  name: 'aks-chat-backend'
  properties: {
    description: 'AKS chat app internal load balancer'
    url: backendUrl
    protocol: 'http'
    tls: {
      validateCertificateChain: false
      validateCertificateName: false
    }
  }
}

// ── API definition ────────────────────────────────────────────────────────

resource chatApi 'Microsoft.ApiManagement/service/apis@2024-05-01' = {
  parent: apim
  name: 'chat-api'
  properties: {
    displayName: 'Chat API'
    path: 'chat'
    protocols: ['http', 'https']
    subscriptionRequired: false
    serviceUrl: backendUrl
  }
}

resource chatApiGet 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = {
  parent: chatApi
  name: 'get-all'
  properties: {
    displayName: 'GET Wildcard'
    method: 'GET'
    urlTemplate: '/*'
    responses: []
  }
}

resource chatApiPost 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = {
  parent: chatApi
  name: 'post-all'
  properties: {
    displayName: 'POST Wildcard'
    method: 'POST'
    urlTemplate: '/*'
    responses: []
  }
}

// Forward all requests to AKS backend
resource chatApiPolicy 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = {
  parent: chatApi
  name: 'policy'
  properties: {
    format: 'xml'
    value: '''
<policies>
  <inbound>
    <base />
    <set-backend-service backend-id="aks-chat-backend" />
    <set-header name="X-Forwarded-Prefix" exists-action="override"><value>/chat</value></set-header>
  </inbound>
  <backend>
    <base />
  </backend>
  <outbound>
    <base />
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
'''
  }
}

// ── Diagnostics ───────────────────────────────────────────────────────────

resource apimDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${name}'
  scope: apim
  properties: {
    workspaceId: logWorkspace.id
    logs: [{ categoryGroup: 'allLogs', enabled: true }]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
}

// ── Outputs ───────────────────────────────────────────────────────────────

output resourceId string = apim.id
output resourceName string = apim.name
output gatewayUrl string = apim.properties.gatewayUrl
output principalId string = apim.identity.principalId
