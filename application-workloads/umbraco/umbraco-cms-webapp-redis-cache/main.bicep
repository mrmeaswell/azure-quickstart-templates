@description('The name of the action group.')
param actionGroupName string

@description('The short name of the action group.')
param actionGroupShortName string

@description('The id of the underlying Application Insights resource.')
param appInsightsResource string

@description('Name of azure web app.')
param appName string

@description('Choose either Standard or Premium Azure Web Apps pricing tiers. It defaults to Standard.')
@allowed([
  'Standard'
  'Premium'
])
param appServiceTier string = 'Standard'

@description('Worker Size( 0=Small, 1=Medium, 2=Large )')
@allowed([
  '0'
  '1'
  '2'
])
param appServiceWorkerSize string = '0'

@description('SQL Azure DB Server name')
param dbServerName string

@description('SQL Azure DB administrator  user login')
param dbAdministratorLogin string

@description('Database admin user password')
@secure()
param dbAdministratorLoginPassword string

@description('Database Name')
param dbName string

@description('SQL DB appServiceTier : Basic,Standard,Premium')
@allowed([
  'Basic'
  'Standard'
  'Premium'
])
param dbEdition string = 'Standard'

@description('Non-admin Database User. Must be Unique')
param nonAdminDatabaseUsername string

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

@description('Redis Cache Name')
param redisCacheName string

@description('Redis Cache appServiceTier - Basic , Standard')
@allowed([
  'Basic'
  'Standard'
])
param redisCacheServiceTier string = 'Standard'

@description('A list of strings representing the email addresses to send alerts to.')
param emails array

@description('Location for all resources.')
param location string = resourceGroup().location
param packageUri string

var appInsightsRegion = location
var storageAccountName = '${uniqueString(resourceGroup().id)}standardsa'
var umbracoAdminWebAppName = '${appName}adminapp'
var appServicePlanName = '${appName}serviceplan'

resource actionGroup 'microsoft.insights/actionGroups@2019-06-01' = {
  name: actionGroupName
  location: 'global'
  properties: {
    groupShortName: actionGroupShortName
    enabled: true
    emailReceivers: [
      {
        name: 'test'
        emailAddress: emails[0]
        useCommonAlertSchema: true
      }
    ]
  }
}

resource redisCache 'Microsoft.Cache/Redis@2024-03-01' = {
  name: redisCacheName
  location: location
  properties: {
    sku: {
      name: redisCacheServiceTier
      family: 'C'
      capacity: 0
    }
    redisVersion: '2.8'
    enableNonSslPort: true
  }
}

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
  properties: {
    edition: dbEdition
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    requestedServiceObjectiveId: 'F1173C43-91BD-4AAA-973C-54E79E15235B'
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
}

resource appServicePlan 'Microsoft.Web/serverfarms@2014-06-01' = {
  name: appServicePlanName
  location: location
  properties: {
    name: appServicePlanName
    appServiceTier: appServiceTier
    workerSize: appServiceWorkerSize
    numberOfWorkers: 1
  }
}

resource app 'Microsoft.Web/Sites@2015-02-01' = {
  name: appName
  location: location
  tags: {
    'hidden-related:/subscriptions/${subscription().subscriptionId}/resourcegroups/${resourceGroup().name}/providers/Microsoft.Web/serverfarms/${appServicePlanName}': 'empty'
  }
  properties: {
    name: appName
    serverFarmId: appServicePlan.id
  }
}

resource appName_MSDeploy 'Microsoft.Web/Sites/Extensions@2014-06-01' = {
  parent: app
  name: 'MSDeploy'
  properties: {
    packageUri: packageUri
    dbType: 'SQL'
    connectionString: 'Data Source=tcp:${dbServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${dbName};User Id=${dbAdministratorLogin}@${dbServerName};Password=${dbAdministratorLoginPassword};'
    setParameters: {
      'Application Path': appName
      'Database Server': dbServer.properties.fullyQualifiedDomainName
      'Database Name': dbName
      'Database Username': nonAdminDatabaseUsername
      'Database Password': nonAdminDatabasePassword
      'Database Administrator': dbAdministratorLogin
      'Database Administrator Password': dbAdministratorLoginPassword
      azurestoragerootUrl: 'https://${storageAccountName}.blob.${environment().suffixes.storage}'
      azurestoragecontainerName: 'media'
      azurestorageconnectionString: 'DefaultEndpointsProtocol=https;AccountName=${storageAccountName};AccountKey=${listKeys(storageAccountName,'2021-04-01').keys[0].value}'
      rediscachehost: '${redisCacheName}.redis.cache.windows.net'
      rediscacheport: '6379'
      rediscacheaccessKey: listKeys(redisCache.id, '2020-06-01').primaryKey
      azurestoragecacheControl: '*|public, max-age=31536000;js|no-cache'
    }
  }
  dependsOn: [
    appName_web
    dbServerName_db
    storageAccount
  ]
}

resource appName_connectionstrings 'Microsoft.Web/Sites/config@2020-12-01' = {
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

resource appName_web 'Microsoft.Web/Sites/config@2020-12-01' = {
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

resource appServicePlanName_scaleset 'microsoft.insights/autoscalesettings@2014-04-01' = {
  name: '${appServicePlanName}-scaleset'
  location: appInsightsRegion
  tags: {
    'hidden-link:/subscriptions/${subscription().subscriptionId}/resourcegroups/${resourceGroup().name}/providers/Microsoft.Web/serverfarms/${appServicePlanName}': 'Resource'
  }
  properties: {
    profiles: [
      {
        name: 'Default'
        capacity: {
          minimum: 1
          maximum: 2
          default: 1
        }
        rules: [
          {
            metricTrigger: {
              metricName: 'CpuPercentage'
              metricResourceUri: '${resourceGroup().id}/providers/Microsoft.Web/serverfarms/${appServicePlanName}'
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
              value: 1
              cooldown: 'PT10M'
            }
          }
          {
            metricTrigger: {
              metricName: 'CpuPercentage'
              metricResourceUri: '${resourceGroup().id}/providers/Microsoft.Web/serverfarms/${appServicePlanName}'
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
              value: 1
              cooldown: 'PT1H'
            }
          }
        ]
      }
    ]
    enabled: false
    name: '${appServicePlanName}-scaleset'
    targetResourceUri: '${resourceGroup().id}/providers/Microsoft.Web/serverfarms/${appServicePlanName}'
  }
  dependsOn: [
    appServicePlan
  ]
}

resource ServerErrors_app 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'ServerErrors ${appName}'
  location: 'global'
  tags: {
    'hidden-link:${resourceGroup().id}/providers/Microsoft.Web/sites/${appName}': 'Resource'
  }
  properties: {
    severity: 1
    enabled: true
    scopes: [
      app.id
    ]
    targetResourceType: 'Microsoft.Web/sites'
    targetResourceRegion: location
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'Microsoft.Web/sites${appName}-5XX-errors'
          metricName: 'Http5xx'
          operator: 'GreaterThan'
          threshold: 0
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
        {
          name: 'Microsoft.Web/sites${appName}-403-errors'
          metricName: 'Http403'
          operator: 'GreaterThan'
          threshold: 0
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
      componentId: appInsightsResource
      metricName: '${appName}server errors'
    }
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
  }
}

resource The_average_CPU_is_high_across_all_the_instances_of_appServicePlan 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'The average CPU is high across all the instances of ${appServicePlanName}'
  location: 'global'
  tags: {
    'hidden-link:/subscriptions/${subscription().subscriptionId}/resourcegroups/${resourceGroup().name}/providers/Microsoft.Web/serverfarms/${appServicePlanName}': 'Resource'
  }
  properties: {
    severity: 1
    enabled: true
    scopes: [
      appServicePlan.id
    ]
    targetResourceType: 'Microsoft.Web/serverfarms'
    targetResourceRegion: location
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'Microsoft.Web/serverfarms/${appServicePlanName}-cpupercentage'
          metricName: 'CpuPercentage'
          operator: 'GreaterThan'
          threshold: 90
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
      componentId: appInsightsResource
      metricName: 'The average CPU is high across all the instances of ${appServicePlanName}'
    }
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
  }
}

resource LongHttpQueue_appServicePlan 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'LongHttpQueue ${appServicePlanName}'
  location: 'global'
  tags: {
    'hidden-link:/subscriptions/${subscription().subscriptionId}/resourcegroups/${resourceGroup().name}/providers/Microsoft.Web/serverfarms/${appServicePlanName}': 'Resource'
  }
  properties: {
    severity: 1
    enabled: true
    scopes: [
      appServicePlan.id
    ]
    targetResourceType: 'Microsoft.Web/serverfarms'
    targetResourceRegion: location
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'Microsoft.Web/serverfarms/${appServicePlanName}-httpqueuelegth'
          metricName: 'HttpQueueLength'
          operator: 'GreaterThan'
          threshold: 100
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
      componentId: appInsightsResource
      metricName: 'The HTTP queue for the instances of ${appServicePlanName} has a large number of pending requests.'
    }
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
  }
}

resource umbracoAdminWebApp 'Microsoft.Web/Sites@2015-02-01' = {
  name: umbracoAdminWebAppName
  location: location
  tags: {
    'hidden-related:/subscriptions/${subscription().subscriptionId}/resourcegroups/${resourceGroup().name}/providers/Microsoft.Web/serverfarms/${appServicePlanName}': 'empty'
  }
  properties: {
    name: umbracoAdminWebAppName
    serverFarmId: appServicePlan.id
  }
}

resource umbracoAdminWebAppName_MSDeploy 'Microsoft.Web/Sites/Extensions@2014-06-01' = {
  parent: umbracoAdminWebApp
  name: 'MSDeploy'
  properties: {
    packageUri: packageUri
    dbType: 'SQL'
    connectionString: 'Data Source=tcp:${dbServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${dbName};User Id=${dbAdministratorLogin}@${dbServerName};Password=${dbAdministratorLoginPassword};'
    setParameters: {
      'Application Path': umbracoAdminWebAppName
      'Database Server': dbServer.properties.fullyQualifiedDomainName
      'Database Name': dbName
      'Database Username': '${nonAdminDatabaseUsername}admin'
      'Database Password': nonAdminDatabasePassword
      'Database Administrator': dbAdministratorLogin
      'Database Administrator Password': dbAdministratorLoginPassword
      azurestoragerootUrl: 'https://${storageAccountName}.blob.${environment().suffixes.storage}'
      azurestoragecontainerName: 'media'
      azurestorageconnectionString: 'DefaultEndpointsProtocol=https;AccountName=${storageAccountName};AccountKey=${listKeys(storageAccountName,'2021-04-01').keys[0].value}'
      rediscachehost: '${redisCacheName}.redis.cache.windows.net'
      rediscacheport: '6379'
      rediscacheaccessKey: listKeys(redisCache.id, '2020-06-01').primaryKey
      azurestoragecacheControl: '*|public, max-age=31536000;js|no-cache'
    }
  }
  dependsOn: [
    umbracoAdminWebAppName_web
    dbServerName_db
    storageAccount
  ]
}

resource umbracoAdminWebAppName_connectionstrings 'Microsoft.Web/Sites/config@2020-12-01' = {
  parent: umbracoAdminWebApp
  name: 'connectionstrings'
  properties: {
    defaultConnection: {
      value: 'Data Source=tcp:${dbServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${dbName};User Id=${dbAdministratorLogin}@${dbServerName};Password=${dbAdministratorLoginPassword};'
      type: 'SQLAzure'
    }
  }
  dependsOn: [
    dbServerName_db
    umbracoAdminWebAppName_MSDeploy
  ]
}

resource umbracoAdminWebAppName_web 'Microsoft.Web/Sites/config@2020-12-01' = {
  parent: umbracoAdminWebApp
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
