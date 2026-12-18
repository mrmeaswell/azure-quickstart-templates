@description('Name of azure web app')
param appName string = 'umbraco${uniqueString(resourceGroup().id)}'

@description('Tier for Service Plan')
@allowed([
  'Standard'
  'Premium'
  'PremiumV2'
])
param servicePlanTier string = 'PremiumV2'

@description('Size for Service Plan')
@allowed([
  'S1'
  'S2'
  'S3'
  'P1'
  'P2'
  'P3'
  'P1V2'
  'P2V2'
  'P3V3'
])
param servicePlanSku string = 'P1V2'

@description('SQL Azure DB Server name')
param dbServerName string = 'umbraco${uniqueString(resourceGroup().id)}'

@description('SQL Azure DB administrator  user login')
param dbAdministratorLogin string

@description('Database admin user password')
@secure()
param dbAdministratorLoginPassword string

@description('Database Name')
param dbName string = 'umbraco-db'

@description('Non-admin Database User. Must be Unique')
param nonAdminDatabaseUserName string

@description('Non-admin Database User password')
@secure()
param nonAdminDatabasePassword string

@description('Storage Account Type : Standard-LRS, Standard-GRS,Standard-RAGRS,Standard-ZRS')
@allowed([
  'Standard_LRS'
  'Standard_GRS'
  'Standard_RAGRS'
  'Standard_ZRS'
])
param storageAccountType string = 'Standard_LRS'

@description('Location for all resources.')
param location string = resourceGroup().location

@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

var storageAccountName = '${uniqueString(resourceGroup().id)}standardsa'
var appServicePlanName = '${appName}serviceplan'

resource dbServer 'Microsoft.Sql/servers@2023-08-01' = {
  name: dbServerName
  location: location
  properties: {
    administratorLogin: dbAdministratorLogin
    administratorLoginPassword: dbAdministratorLoginPassword
    version: '12.0'
  }
}

resource dbServerName_db 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: dbServer
  name: '${dbName}'
  location: location
  sku: {
    name: 'S0'
    tier: 'Standard'
  }
  kind: 'v12.0,user'
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
  }
}

resource dbServerName_AllowAllWindowsAzureIps 'Microsoft.Sql/servers/firewallrules@2023-08-01' = {
  parent: dbServer
  name: 'AllowAllWindowsAzureIps'
  location: location
  properties: {
    endIpAddress: '0.0.0.0'
    startIpAddress: '0.0.0.0'
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: storageAccountType
  }
  kind: 'StorageV2'
}

resource appServicePlan 'Microsoft.Web/serverFarms@2020-06-01' = {
  name: appServicePlanName
  location: location
  sku: {
    tier: servicePlanTier
    name: servicePlanSku
  }
  kind: 'linux'
  properties: {}
}

resource app 'Microsoft.Web/Sites@2020-06-01' = {
  name: appName
  location: location
  tags: {
    'hidden-related:${appServicePlan.id}': 'empty'
  }
  properties: {
    name: appName
    serverFarmId: appServicePlan.id
  }
}

resource appName_MSDeploy 'Microsoft.Web/Sites/Extensions@2020-06-01' = {
  parent: app
  name: 'MSDeploy'
  properties: {
    packageUri: uri(_artifactsLocation, 'UmbracoCms.WebPI.7.4.3.zip${_artifactsLocationSasToken}')
    dbType: 'SQL'
    connectionString: 'Data Source=tcp:${dbServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${dbName};User Id=${dbAdministratorLogin}@${dbServerName};Password=${dbAdministratorLoginPassword};'
    setParameters: {
      'Application Path': appName
      'Database Server': dbServer.properties.fullyQualifiedDomainName
      'Database Name': dbName
      'Database Username': nonAdminDatabaseUserName
      'Database Password': nonAdminDatabasePassword
      'Database Administrator': dbAdministratorLogin
      'Database Administrator Password': dbAdministratorLoginPassword
    }
  }
  dependsOn: [
    appName_web
    dbServerName_db
    storageAccount
  ]
}

resource appName_connectionstrings 'Microsoft.Web/Sites/config@2020-06-01' = {
  parent: app
  name: 'connectionstrings'
  properties: {
    defaultConnection: {
      value: 'Data Source=tcp:${dbServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${dbName};User Id=${dbAdministratorLogin}@${dbServerName};Password=${dbAdministratorLoginPassword};'
      type: 'SQLAzure'
    }
  }
  dependsOn: [
    dbServerName_db
    appName_MSDeploy
  ]
}

resource appName_web 'Microsoft.Web/Sites/config@2020-06-01' = {
  parent: app
  name: 'web'
  properties: {
    phpVersion: 'off'
    netFrameworkVersion: 'v4.5'
    use32BitWorkerProcess: 'true'
    webSocketsEnabled: true
    alwaysOn: 'true'
    httpLoggingEnabled: true
    logsDirectorySizeLimit: 40
  }
}

resource appServicePlanName_scaleset 'microsoft.insights/autoscalesettings@2015-04-01' = {
  name: '${appServicePlanName}-scaleset'
  location: location
  tags: {
    'hidden-link:${appServicePlan.id}': 'Resource'
  }
  properties: {
    profiles: [
      {
        name: 'Default'
        capacity: {
          minimum: '1'
          maximum: '2'
          default: '1'
        }
        rules: [
          {
            metricTrigger: {
              metricName: 'CpuPercentage'
              metricResourceUri: appServicePlan.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT10M'
              timeAggregation: 'Average'
              operator: 'GreaterThan'
              threshold: 80
            }
            scaleAction: {
              direction: 'Increase'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT10M'
            }
          }
          {
            metricTrigger: {
              metricName: 'CpuPercentage'
              metricResourceUri: appServicePlan.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT1H'
              timeAggregation: 'Average'
              operator: 'LessThan'
              threshold: 60
            }
            scaleAction: {
              direction: 'Decrease'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT1H'
            }
          }
        ]
      }
    ]
    enabled: false
    name: '${appServicePlanName}-scaleset'
    targetResourceUri: appServicePlan.id
  }
}

resource appName_appin 'microsoft.insights/components@2020-02-02-preview' = {
  name: '${appName}-appin'
  location: location
  tags: {
    'hidden-link:${app.id}': 'Resource'
  }
  properties: {
    ApplicationId: appName
    Application_Type: 'web'
  }
}
