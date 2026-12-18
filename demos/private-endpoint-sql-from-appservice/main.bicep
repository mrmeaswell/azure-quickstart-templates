@description('The administrator username of the SQL logical server')
param sqlAdministratorLogin string

@description('The administrator password of the SQL logical server.')
@secure()
param sqlAdministratorLoginPassword string

@description('Location for all resources.')
param location string = resourceGroup().location

@description('The base URI where artifacts required by this template are located.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated. Use the defaultValue if the staging location is not secured.')
@secure()
param _artifactsLocationSasToken string = ''

@description('Private Dns Zone Name ')
param privateDnsZoneName string

var vnetName = 'myVirtualNetwork'
var vnetAddressPrefix = '10.0.0.0/16'
var subnet1Prefix = '10.0.0.0/24'
var subnet1Name = 'mySubnet'
var subnetAppServicePrefix = '10.0.1.0/24'
var subnetAppServiceName = 'subnetAppService'
var sqlServerName = 'sqlserver${uniqueString(resourceGroup().id)}'
var databaseName = '${sqlServerName}/sample-db'
var privateEndpointName = 'myPrivateEndpoint'
var pvtendpointdnsgroupname_var = '${privateEndpointName}/mydnsgroupname'
var websitename_var = take('webapppvl${uniqueString(resourceGroup().id)}', 15)
var appServicePlanName = take('appSrvPln${uniqueString(resourceGroup().id)}', 15)

resource sqlServer 'Microsoft.Sql/servers@2023-08-01' = {
  name: sqlServerName
  location: location
  tags: {
    displayName: sqlServerName
  }
  kind: 'v12.0'
  properties: {
    administratorLogin: sqlAdministratorLogin
    administratorLoginPassword: sqlAdministratorLoginPassword
    version: '12.0'
    publicNetworkAccess: 'Disabled'
  }
}

resource database 'Microsoft.Sql/servers/databases@2023-08-01' = {
  name: databaseName
  location: location
  tags: {
    displayName: databaseName
  }
  sku: {
    name: 'Basic'
    tier: 'Basic'
    capacity: 5
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    edition: 'Basic'
    maxSizeBytes: 104857600
    requestedServiceObjectiveName: 'Basic'
    sampleName: 'AdventureWorksLT'
  }
  dependsOn: [
    sqlServer
  ]
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressPrefix
      ]
    }
    subnets: [
      {
        name: subnet1Name
        properties: {
          addressPrefix: subnet1Prefix
          privateEndpointNetworkPolicies: 'Disabled'
        }
      }
      {
        name: subnetAppServiceName
        properties: {
          addressPrefix: subnetAppServicePrefix
          delegations: [
            {
              name: 'delegation'
              properties: {
                serviceName: 'Microsoft.Web/serverfarms'
              }
            }
          ]
        }
      }
    ]
  }
}

resource privateEndpoint 'Microsoft.Network/privateEndpoints@2024-01-01' = {
  name: privateEndpointName
  location: location
  properties: {
    subnet: {
      id: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, subnet1Name)
    }
    privateLinkServiceConnections: [
      {
        name: privateEndpointName
        properties: {
          privateLinkServiceId: sqlServer.id
          groupIds: [
            'sqlServer'
          ]
        }
      }
    ]
  }
  dependsOn: [
    vnet
  ]
}

resource privateDnsZone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: privateDnsZoneName
  location: 'global'
  dependsOn: [
    vnet
  ]
}

resource privateDnsZoneName_privateDnsZoneName_link 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: privateDnsZone
  name: '${privateDnsZoneName}-link'
  location: 'global'
  properties: {
    registrationEnabled: false
    virtualNetwork: {
      id: vnet.id
    }
  }
}

resource pvtendpointdnsgroupname 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-01-01' = {
  name: pvtendpointdnsgroupname_var
  location: location
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'config1'
        properties: {
          privateDnsZoneId: privateDnsZone.id
        }
      }
    ]
  }
  dependsOn: [
    privateEndpoint
  ]
}

resource appServicePlan 'Microsoft.Web/serverfarms@2020-12-01' = {
  name: appServicePlanName
  location: location
  sku: {
    name: 'P1v2'
    capacity: 1
  }
  tags: {
    displayName: appServicePlanName
  }
  properties: {
    name: appServicePlanName
  }
}

resource websitename 'Microsoft.Web/sites@2020-12-01' = {
  name: websitename_var
  location: location
  tags: {
    displayName: websitename_var
  }
  properties: {
    name: websitename_var
    serverFarmId: appServicePlan.id
    siteConfig: {
      connectionStrings: [
        {
          name: 'sampledbContext'
          connectionString: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=sample-db;Persist Security Info=False;User ID=${sqlAdministratorLogin};Password=${sqlAdministratorLoginPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
          type: 'SQLAzure'
        }
      ]
    }
  }
}

resource websitename_appsettings 'Microsoft.Web/sites/config@2019-08-01' = {
  parent: websitename
  name: 'appsettings'
  tags: {
    displayName: 'WebAppSettings'
  }
  properties: {
    WEBSITE_VNET_ROUTE_ALL: '1'
    WEBSITE_DNS_SERVER: '168.63.129.16'
  }
  dependsOn: [
    websitename_MSDeploy
  ]
}

resource websitename_MSDeploy 'Microsoft.Web/sites/extensions@2019-08-01' = {
  parent: websitename
  name: 'MSDeploy'
  location: location
  tags: {
    displayName: 'Web Deploy for webapppvtlink'
  }
  properties: {
    packageUri: uri(_artifactsLocation, 'artifacts/AdventureWorks.Web.zip${_artifactsLocationSasToken}')
    dbType: 'None'
    setParameters: {
      'IIS Web Application Name': websitename_var
    }
  }
}

resource websitename_virtualNetwork 'Microsoft.Web/sites/networkConfig@2019-08-01' = {
  parent: websitename
  name: 'virtualNetwork'
  location: location
  properties: {
    subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, subnetAppServiceName)
    swiftSupported: true
  }
  dependsOn: [
    websitename_MSDeploy
  ]
}
