@description('The Azure Cosmos DB database account name.')
@minLength(3)
param databaseAccountName string

@description('The Azure Cosmos DB default consistency level for this account.')
@allowed([
  'Eventual'
  'Strong'
  'Session'
  'BoundedStaleness'
])
param consistencyLevel string = 'Session'

@description('When consistencyLevel is set to BoundedStaleness, then this value is required, otherwise it can be ignored.')
@minValue(10)
@maxValue(1000)
param maxStalenessPrefix int = 10

@description('When consistencyLevel is set to BoundedStaleness, then this value is required, otherwise it can be ignored.')
@minValue(5)
@maxValue(600)
param maxIntervalInSeconds int = 5

@description('The SQL server admin username.')
@minLength(1)
param sqlServerAdminLogin string

@description('The SQL server admin password')
@secure()
param sqlServerAdminLoginPassword string

@description('The SQL database name')
@minLength(1)
param sqlDatabaseName string

@description('The SQL database collation')
@minLength(1)
param sqlDatabaseCollation string = 'SQL_Latin1_General_CP1_CI_AS'

@description('The SQL server edition')
@allowed([
  'Basic'
  'Standard'
  'Premium'
])
param sqlDatabaseEdition string = 'Basic'

@description('Describes the performance level for Edition')
@allowed([
  'Basic'
  'S0'
  'S1'
  'S2'
  'P1'
  'P2'
  'P3'
])
param sqldatabaseRequestedServiceObjectiveName string = 'Basic'

@description('The name of the Web App')
@minLength(1)
param webAppName string

@description('The Web App pricing tier')
@allowed([
  'F1'
  'D1'
  'B1'
  'S1'
])
param webAppSKU string = 'F1'

@description('The Web App worker size')
@allowed([
  '0'
  '1'
  '2'
])
param workerSize string = '0'

@description('The storage account type')
@allowed([
  'Standard_LRS'
  'Standard_ZRS'
  'Standard_GRS'
  'Standard_RAGRS'
  'Premium_LRS'
])
param storageAccountType string = 'Standard_LRS'

@description('The azure search instance name')
param azureSearchname string

@description('The azure search instance tier.')
@allowed([
  'free'
  'standard'
  'standard2'
])
param azureSearchSku string = 'free'

@description('The number of search replicas')
@allowed([
  1
  2
  3
  4
  5
  6
])
param azureSearchReplicaCount int = 1

@description('The number of search partitions')
@allowed([
  1
  2
  3
  4
  6
  12
])
param azureSearchPartitionCount int = 1

@description('The Azure Cosmos DB offer type')
@allowed([
  'Standard'
])
param documentDBOfferType string = 'Standard'

@description('Location for all resources.')
param location string = resourceGroup().location

@description('Location for Insights.')
param insightsLocation string

var sqlServerName = '${uniqueString(resourceGroup().id)}sqlserver'
var storageAccountName = '${uniqueString(resourceGroup().id)}storage'

resource databaseAccount 'Microsoft.DocumentDB/databaseAccounts@2024-05-15' = {
  name: databaseAccountName
  location: location
  tags: {
    displayName: 'DocumentDB'
  }
  properties: {
    name: databaseAccountName
    databaseAccountOfferType: documentDBOfferType
    consistencyPolicy: {
      defaultConsistencyLevel: consistencyLevel
      maxStalenessPrefix: maxStalenessPrefix
      maxIntervalInSeconds: maxIntervalInSeconds
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
      }
    ]
  }
}

resource sqlServer 'Microsoft.Sql/servers@2023-08-01' = {
  name: sqlServerName
  location: location
  tags: {
    displayName: 'SQL Server'
  }
  properties: {
    administratorLogin: sqlServerAdminLogin
    administratorLoginPassword: sqlServerAdminLoginPassword
    version: '12.0'
  }
}

resource sqlServerName_AllowAllWindowsAzureIps 'Microsoft.Sql/servers/firewallrules@2023-08-01' = {
  parent: sqlServer
  name: 'AllowAllWindowsAzureIps'
  location: location
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

resource sqlServerName_sqlDatabase 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: sqlServer
  name: '${sqlDatabaseName}'
  location: location
  tags: {
    displayName: 'SQL Database'
  }
  properties: {
    collation: sqlDatabaseCollation
    edition: sqlDatabaseEdition
    maxSizeBytes: '1073741824'
    requestedServiceObjectiveName: sqldatabaseRequestedServiceObjectiveName
  }
}

resource webApp 'Microsoft.Web/serverfarms@2020-12-01' = {
  name: webAppName
  location: location
  tags: {
    displayName: 'App Service Plan'
  }
  sku: {
    name: webAppSKU
  }
  properties: {
    name: webAppName
    workerSize: workerSize
    numberOfWorkers: 1
  }
}

resource Microsoft_Web_sites_webApp 'Microsoft.Web/sites@2020-12-01' = {
  name: webAppName
  location: location
  tags: {
    'hidden-related:${resourceGroup().id}/providers/Microsoft.Web/serverfarms/${webAppName}': 'Resource'
    displayName: 'Web App'
  }
  properties: {
    name: webAppName
    serverFarmId: webApp.id
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  tags: {
    displayName: 'Storage Account'
  }
  sku: {
    name: storageAccountType
  }
}

resource azureSearchname_resource 'Microsoft.Search/searchServices@2020-08-01' = {
  name: azureSearchname
  location: location
  tags: {
    displayName: 'Azure Search'
  }
  sku: {
    name: azureSearchSku
  }
  properties: {
    replicaCount: azureSearchReplicaCount
    partitionCount: azureSearchPartitionCount
  }
}

resource appinsights 'Microsoft.Insights/components@2020-02-02-preview' = {
  name: 'appinsights'
  location: insightsLocation
  tags: {
    displayName: 'Application Insights'
  }
  properties: {
    ApplicationId: webAppName
  }
  dependsOn: [
    Microsoft_Web_sites_webApp
  ]
}
