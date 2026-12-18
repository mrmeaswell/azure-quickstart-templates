@description('Principal ID of the Azure Active Directory Application')
param azureADAppPrincipalID string

@description('Use an existing Role or create a new custom Role Definition')
@allowed([
  'new'
  'existing'
])
param newOrExistingRole string = 'existing'

@description('Role ID of an existing Role Definition')
param existingRoleID string = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'

@description('Role name for the new Custom Role Definition')
param customRoleName string = ''

@description('Name of the Storage Account')
param storageAccountName string

@description('Location of the Storage Account')
param location string = resourceGroup().location

@description('Azure Storage Redundancy and Replication')
@allowed([
  'Standard_LRS'
  'Standard_GRS'
  'Standard_RAGRS'
  'Standard_ZRS'
  'Premium_LRS'
  'Premium_ZRS'
  'Standard_GZRS'
  'Standard_RAGZRS'
])
param storageSKUName string = 'Standard_RAGRS'

@description('Performance tiers for block blob storage')
@allowed([
  'Standard'
  'Premium'
])
param storageSKUTier string = 'Standard'

@description('Type of storage account')
@allowed([
  'Storage'
  'StorageV2'
  'BlobStorage'
  'FileStorage'
  'BlockBlobStorage'
])
param storageKind string = 'StorageV2'

@description('Access tiers for Azure Blob Storage')
@allowed([
  'Hot'
  'Cool'
])
param accessTier string = 'Hot'

var roleDefinitionId_var = guid(subscription().id, string(customRoleName))

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: storageSKUName
    tier: storageSKUTier
  }
  kind: storageKind
  properties: {
    accessTier: accessTier
    allowSharedKeyAccess: false
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
  }
}

resource roleDefinitionId 'Microsoft.Authorization/roleDefinitions@2018-07-01' = if (newOrExistingRole == 'new') {
  name: roleDefinitionId_var
  properties: {
    roleName: customRoleName
    description: 'Role definition for ILM specific AD Application to access a Storage Account'
    type: 'customRole'
    isCustom: true
    permissions: [
      {
        actions: [
          'Microsoft.Storage/storageAccounts/blobServices/containers/write'
          'Microsoft.Storage/storageAccounts/blobServices/containers/delete'
        ]
        dataActions: [
          'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/read'
          'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/write'
          'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/delete'
        ]
      }
    ]
    assignableScopes: [
      subscriptionResourceId('Microsoft.Resources/resourceGroups', resourceGroup().name)
    ]
  }
}

resource azureADAppPrincipalID_newOrExistingRole_new_Microsoft_Authorization_roleDefinitions_roleDefinitionId_Microsoft_Authorization_roleDefinitions_existingRoleID_id 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(
    azureADAppPrincipalID,
    ((newOrExistingRole == 'new')
      ? roleDefinitionId.id
      : resourceId('Microsoft.Authorization/roleDefinitions/', existingRoleID)),
    resourceGroup().id
  )
  properties: {
    roleDefinitionId: ((newOrExistingRole == 'new')
      ? roleDefinitionId.id
      : resourceId('Microsoft.Authorization/roleDefinitions/', existingRoleID))
    principalId: azureADAppPrincipalID
    principalType: 'ServicePrincipal'
  }
}

output StrorageAccountName string = storageAccountName
output storageBlobServiceEndpoint string = storageAccount.properties.primaryEndpoints.blob
output RoleDefinition string = ((newOrExistingRole == 'new') ? customRoleName : existingRoleID)
