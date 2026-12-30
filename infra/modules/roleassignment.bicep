param principalId string
param roleDefinitionId string
param scopeResourceId string
@allowed(['acr', 'foundry', 'keyvault'])
param resourceType string

var resourceName = last(split(scopeResourceId, '/'))
var assignmentName = guid(scopeResourceId, principalId, roleDefinitionId)
var properties = {
  principalId: principalId
  roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleDefinitionId)
  principalType: 'ServicePrincipal'
}

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = if (resourceType == 'acr') {
  name: resourceName
}
resource foundry 'Microsoft.CognitiveServices/accounts@2025-06-01' existing = if (resourceType == 'foundry') {
  name: resourceName
}
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = if (resourceType == 'keyvault') {
  name: resourceName
}

resource acrAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (resourceType == 'acr') {
  name: assignmentName
  scope: acr
  properties: properties
}
resource foundryAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (resourceType == 'foundry') {
  name: assignmentName
  scope: foundry
  properties: properties
}
resource vaultAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (resourceType == 'keyvault') {
  name: assignmentName
  scope: vault
  properties: properties
}
