param principalId string
param roleDefinitionId string
param scopeResourceId string
@allowed(['acr', 'openai', 'hub', 'project', 'keyvault'])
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
resource openai 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = if (resourceType == 'openai') {
  name: resourceName
}
resource workspace 'Microsoft.MachineLearningServices/workspaces@2024-10-01' existing = if (contains(['hub', 'project'], resourceType)) {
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
resource openaiAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (resourceType == 'openai') {
  name: assignmentName
  scope: openai
  properties: properties
}
resource workspaceAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (contains(['hub', 'project'], resourceType)) {
  name: assignmentName
  scope: workspace
  properties: properties
}
resource vaultAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (resourceType == 'keyvault') {
  name: assignmentName
  scope: vault
  properties: properties
}
