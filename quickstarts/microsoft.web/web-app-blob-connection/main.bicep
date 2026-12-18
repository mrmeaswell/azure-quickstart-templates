@description('Name of AppSvc Plan.')
@minLength(1)
param webAppSvcPlanName string = 'AppSvcPlan'

@description('App Svc Plan SKU.')
param webAppSvcPlanSku string = 'S1'

@description('Size of AppSvc Worker.')
@allowed([
  '0'
  '1'
  '2'
])
param webAppSvcPlanWorkerSize string = '0'

@description('Name of web site.')
@minLength(1)
param webAppName string

@description('Storage Account to access blob storage.')
param storageAccountName string

@description('WebDeploy package location.')
param deployPackageUri string

@description('Sas token to be appended to DeployPackageURI.')
param sasToken string = ''

@description('Location for all resources.')
param location string = resourceGroup().location

var packageURI = uri(deployPackageUri, concat(sasToken))
var storageAccountId = '${resourceGroup().id}/providers/Microsoft.Storage/storageAccounts/${storageAccountName}'

resource WebAppSvcPlan 'Microsoft.Web/serverfarms@2020-12-01' = {
  name: webAppSvcPlanName
  location: location
  tags: {
    displayName: 'AppSvcPlan'
  }
  sku: {
    name: webAppSvcPlanSku
  }
  properties: {
    name: webAppSvcPlanName
    workerSize: webAppSvcPlanWorkerSize
    numberOfWorkers: 1
  }
}

resource WebApp 'Microsoft.Web/sites@2020-12-01' = {
  name: webAppName
  location: location
  tags: {
    'hidden-related:${resourceGroup().id}/providers/Microsoft.Web/serverfarms/${webAppSvcPlanName}': 'Resource'
    displayName: 'WebApp'
  }
  properties: {
    name: webAppName
    serverFarmId: WebAppSvcPlan.id
  }
}

resource WebAppName_web 'Microsoft.Web/sites/config@2020-12-01' = {
  parent: WebApp
  name: 'web'
  tags: {
    displayName: 'WebAppConfig'
  }
  properties: {
    phpVersion: '5.6'
    netFrameworkVersion: 'v4.6'
    use32BitWorkerProcess: false
    webSocketsEnabled: true
    alwaysOn: false
    remoteDebuggingEnabled: true
    remoteDebuggingVersion: 'VS2017'
  }
}

resource WebAppName_MSDeploy 'Microsoft.Web/sites/extensions@2020-12-01' = {
  parent: WebApp
  name: 'MSDeploy'
  location: location
  tags: {
    displayName: 'WebAppMSDeploy'
  }
  properties: {
    packageUri: packageURI
  }
  dependsOn: [
    WebAppName_web
  ]
}

resource WebAppName_connectionstrings 'Microsoft.Web/sites/config@2020-12-01' = {
  parent: WebApp
  name: 'connectionstrings'
  tags: {
    displayName: 'WebAppConnectionStrings'
  }
  properties: {
    BlobConnection: {
      value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccountName};AccountKey=${listKeys(storageAccountId,'2015-05-01-preview').key1}'
      type: 'Custom'
    }
  }
  dependsOn: [
    WebAppName_MSDeploy
  ]
}
