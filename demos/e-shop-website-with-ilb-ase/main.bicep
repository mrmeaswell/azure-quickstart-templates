@description('Name of the App Service Environment.')
param existingASEName string

@description('Location of the App Service Environment.')
param existingASELocation string

@description('DNS Suffix used for the ILB ASE')
param existingASEDNSSuffix string

@description('Root domain name used to access web apps on internet.')
param dnsSuffix string

@description('Administrator login name of the Azure SQL Server.')
param sqlServerAdministratorLogin string

@description('Administrator login password of the Azure SQL Server.')
@secure()
param sqlServerAdministratorLoginPassword string

@description('Directory ID of the Azure Active Directory used by the Admin App.')
param azureAdTenantId string

@description('Application ID of the Admin App Registration.')
param azureAdClientId string

@description('description')
param appInsightsLocation string

var location = existingASELocation
var vnetName = '${existingASEName}-vnet'
var aseSubnetName = '${existingASEName}-subnet'
var aseSubnetAddressPrefix = '192.168.251.64/26'
var agSubnetName = 'app-gateway-subnet'
var aspName = '${existingASEName}-asp'
var webAppName = '${existingASEName}-web'
var contentAppName = '${existingASEName}-content'
var apiAppName = '${existingASEName}-api'
var adminAppName = '${existingASEName}-admin'
var appInsightsName = '${existingASEName}-app-insights'
var sqlServerName = '${existingASEName}-sql-server'
var storageAccountName = replace(existingASEName, '-', '')
var redisCacheName = '${existingASEName}-cache'
var redisCacheSubnetName = 'redis-cache-subnet'
var redisCacheSubnetAddressPrefix = '192.168.251.0/26'
var redisCacheStaticIP = '192.168.251.62'
var appGatewayName = '${existingASEName}-waf'
var appGatewayPublicIPName = '${existingASEName}-waf-ip'
var appGatewayPublicIPDnsPrefix = '${existingASEName}-waf'
var cdnName = '${existingASEName}-cdn'
var cdnWebAppEndpointName = '${existingASEName}-cdn-web'
var cdnStorageEndpointName = '${existingASEName}-cdn-storage'
var webAppExternalHostName = '${webAppName}.${dnsSuffix}'
var webAppInternalHostName = '${webAppName}.${existingASEDNSSuffix}'
var apiAppInternalHostName = '${apiAppName}.${existingASEDNSSuffix}'
var contentAppExternalHostName = '${contentAppName}.${dnsSuffix}'
var contentAppInternalHostName = '${contentAppName}.${existingASEDNSSuffix}'
var adminAppExternalHostName = '${adminAppName}.${dnsSuffix}'
var adminAppInternalHostName = '${adminAppName}.${existingASEDNSSuffix}'
var sourceCodeRepositoryURL = 'https://github.com/OGCanviz/e-shop-website-with-ilb-ase/'

resource vnetName_redisCacheSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-01-01' = {
  name: '${vnetName}/${redisCacheSubnetName}'
  properties: {
    addressPrefix: redisCacheSubnetAddressPrefix
  }
}

resource vnetName_agSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-01-01' = {
  name: '${vnetName}/${agSubnetName}'
  properties: {
    addressPrefix: aseSubnetAddressPrefix
  }
  dependsOn: [
    vnetName_redisCacheSubnet
  ]
}

resource appInsights 'microsoft.insights/components@2020-02-02' = {
  name: appInsightsName
  location: appInsightsLocation
  properties: {
    Application_Type: 'web'
    Request_Source: 'IbizaWebAppExtensionCreate'
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: 'Standard_RAGRS'
  }
  kind: 'StorageV2'
  properties: {
    supportsHttpsTrafficOnly: false
    accessTier: 'Hot'
    encryption: {
      services: {
        blob: {
          enabled: true
        }
        file: {
          enabled: true
        }
      }
      keySource: 'Microsoft.Storage'
    }
  }
}

resource redisCache 'Microsoft.Cache/Redis@2024-03-01' = {
  name: redisCacheName
  location: location
  properties: {
    sku: {
      name: 'Premium'
      family: 'P'
      capacity: 1
    }
    subnetId: vnetName_redisCacheSubnet.id
    staticIP: redisCacheStaticIP
    enableNonSslPort: true
  }
}

resource asp 'Microsoft.Web/serverfarms@2019-08-01' = {
  name: aspName
  location: location
  kind: 'app'
  properties: {
    name: aspName
    workerSize: '0'
    workerSizeId: '0'
    numberOfWorkers: '1'
    reserved: false
    hostingEnvironment: existingASEName
  }
  sku: {
    tier: 'Isolated'
    name: 'I1'
  }
}

resource contentApp 'Microsoft.Web/sites@2019-08-01' = {
  name: contentAppName
  location: location
  properties: {
    name: contentAppName
    serverFarmId: asp.id
    hostingEnvironment: existingASEName
    siteConfig: {
      alwaysOn: true
      appSettings: [
        {
          name: 'project'
          value: 'src/Web/wwwroot'
        }
      ]
    }
  }
}

resource contentAppName_web 'Microsoft.Web/sites/sourcecontrols@2019-08-01' = {
  parent: contentApp
  name: 'web'
  properties: {
    repoUrl: sourceCodeRepositoryURL
    branch: 'master'
    isManualIntegration: true
  }
}

resource apiApp 'Microsoft.Web/sites@2019-08-01' = {
  name: apiAppName
  location: location
  properties: {
    name: apiAppName
    serverFarmId: asp.id
    hostingEnvironment: existingASEName
    siteConfig: {
      alwaysOn: true
      appSettings: [
        {
          name: 'ApplicationInsights:InstrumentationKey'
          value: reference(appInsights.id, '2020-02-02').InstrumentationKey
        }
        {
          name: 'project'
          value: 'src/API/API.csproj'
        }
      ]
      connectionStrings: [
        {
          name: 'SalesConnection'
          type: 'SQLAzure'
          connectionString: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=Sales;Persist Security Info=False;User ID=${sqlServerAdministratorLogin};Password=${sqlServerAdministratorLoginPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
        }
      ]
    }
  }
}

resource apiAppName_web 'Microsoft.Web/sites/sourcecontrols@2019-08-01' = {
  parent: apiApp
  name: 'web'
  properties: {
    repoUrl: sourceCodeRepositoryURL
    branch: 'master'
    isManualIntegration: true
  }
}

resource adminApp 'Microsoft.Web/sites@2019-08-01' = {
  name: adminAppName
  location: location
  properties: {
    name: adminAppName
    serverFarmId: asp.id
    hostingEnvironment: existingASEName
    siteConfig: {
      alwaysOn: true
      appSettings: [
        {
          name: 'AzureAd:Domain'
          value: ''
        }
        {
          name: 'AzureAd:TenantId'
          value: azureAdTenantId
        }
        {
          name: 'AzureAd:ClientId'
          value: azureAdClientId
        }
        {
          name: 'ODataServiceBaseUrl'
          value: 'http://${apiAppInternalHostName}'
        }
        {
          name: 'ApplicationInsights:InstrumentationKey'
          value: reference(appInsights.id, '2020-02-02').InstrumentationKey
        }
        {
          name: 'project'
          value: 'src/Admin/Admin.csproj'
        }
      ]
    }
  }
}

resource adminAppName_web 'Microsoft.Web/sites/sourcecontrols@2019-08-01' = {
  parent: adminApp
  name: 'web'
  properties: {
    repoUrl: sourceCodeRepositoryURL
    branch: 'master'
    isManualIntegration: true
  }
  dependsOn: [
    apiAppName_web
  ]
}

resource webApp 'Microsoft.Web/sites@2019-08-01' = {
  name: webAppName
  location: location
  properties: {
    name: webAppName
    serverFarmId: asp.id
    hostingEnvironment: existingASEName
    siteConfig: {
      alwaysOn: true
      appSettings: [
        {
          name: 'ODataServiceBaseUrl'
          value: 'http://${apiAppInternalHostName}'
        }
        {
          name: 'cdn:url'
          value: 'http://${reference(cdnName_cdnWebAppEndpoint.id,'2020-09-01').hostName}'
        }
        {
          name: 'CatalogBaseUrl'
          value: 'https://${cdnStorageEndpointName}.azureedge.net'
        }
        {
          name: 'ApplicationInsights:InstrumentationKey'
          value: reference(appInsights.id, '2020-02-02').InstrumentationKey
        }
        {
          name: 'project'
          value: 'src/Web/Web.csproj'
        }
      ]
      connectionStrings: [
        {
          name: 'CatalogConnection'
          type: 'SQLAzure'
          connectionString: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=Catalog;Persist Security Info=False;User ID=${sqlServerAdministratorLogin};Password=${sqlServerAdministratorLoginPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
        }
        {
          name: 'SalesConnection'
          type: 'SQLAzure'
          connectionString: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=Sales;Persist Security Info=False;User ID=${sqlServerAdministratorLogin};Password=${sqlServerAdministratorLoginPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
        }
        {
          name: 'IdentityConnection'
          type: 'SQLAzure'
          connectionString: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=Identity;Persist Security Info=False;User ID=${sqlServerAdministratorLogin};Password=${sqlServerAdministratorLoginPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
        }
        {
          name: 'StorageConnection'
          type: 'Custom'
          connectionString: 'DefaultEndpointsProtocol=https;AccountName=${storageAccountName};AccountKey=${listkeys(storageAccount.id,'2021-04-01').keys[0].value};'
        }
        {
          name: 'RedisConnection'
          type: 'Custom'
          connectionString: '${redisCacheName}.redis.cache.windows.net:6380,password=${listKeys(redisCache.id,'2020-06-01').primaryKey},ssl=True,abortConnect=False'
        }
      ]
    }
  }
}

resource webAppName_web 'Microsoft.Web/sites/sourcecontrols@2019-08-01' = {
  parent: webApp
  name: 'web'
  properties: {
    repoUrl: sourceCodeRepositoryURL
    branch: 'master'
    isManualIntegration: true
  }
  dependsOn: [
    adminAppName_web
  ]
}

resource sqlServer 'Microsoft.Sql/servers@2023-08-01' = {
  location: location
  name: sqlServerName
  properties: {
    administratorLogin: sqlServerAdministratorLogin
    administratorLoginPassword: sqlServerAdministratorLoginPassword
    version: '12.0'
  }
}

resource sqlServerName_Catalog 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: sqlServer
  location: location
  name: 'Catalog'
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    edition: 'Basic'
    zoneRedundant: false
  }
}

resource sqlServerName_Sales 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: sqlServer
  location: location
  name: 'Sales'
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    edition: 'Basic'
    zoneRedundant: false
  }
}

resource sqlServerName_Identity 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: sqlServer
  location: location
  name: 'Identity'
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    edition: 'Basic'
    zoneRedundant: false
  }
}

resource sqlServerName_allow_access_from_aseSubnet 'Microsoft.Sql/servers/virtualNetworkRules@2023-08-01' = {
  parent: sqlServer
  name: 'allow-access-from-${aseSubnetName}'
  properties: {
    virtualNetworkSubnetId: resourceId('Microsoft.Network/virtualNetworks/subnets/', vnetName, aseSubnetName)
  }
}

resource appGateway 'Microsoft.Network/applicationGateways@2024-01-01' = {
  name: appGatewayName
  location: location
  properties: {
    sku: {
      name: 'WAF_Medium'
      tier: 'WAF'
      capacity: 1
    }
    gatewayIPConfigurations: [
      {
        name: 'appGatewayIpConfig'
        properties: {
          subnet: {
            id: vnetName_agSubnet.id
          }
        }
      }
    ]
    frontendIPConfigurations: [
      {
        name: 'appGatewayFrontendIP'
        properties: {
          publicIPAddress: {
            id: appGatewayPublicIP.id
          }
        }
      }
    ]
    frontendPorts: [
      {
        name: 'appGatewayFrontendPort'
        properties: {
          port: 80
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'webAppBackendPool'
        properties: {
          backendAddresses: [
            {
              fqdn: webAppInternalHostName
            }
          ]
        }
      }
      {
        name: 'contentAppBackendPool'
        properties: {
          backendAddresses: [
            {
              fqdn: contentAppInternalHostName
            }
          ]
        }
      }
      {
        name: 'adminAppBackendPool'
        properties: {
          backendAddresses: [
            {
              fqdn: adminAppInternalHostName
            }
          ]
        }
      }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'webAppBackendHttpSettings'
        properties: {
          port: 80
          protocol: 'Http'
          cookieBasedAffinity: 'Disabled'
          pickHostNameFromBackendAddress: false
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', appGatewayName, 'webAppProbe')
          }
        }
      }
      {
        name: 'contentAppBackendHttpSettings'
        properties: {
          port: 80
          protocol: 'Http'
          cookieBasedAffinity: 'Disabled'
          pickHostNameFromBackendAddress: false
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', appGatewayName, 'contentAppProbe')
          }
        }
      }
      {
        name: 'adminAppBackendHttpSettings'
        properties: {
          port: 80
          protocol: 'Http'
          cookieBasedAffinity: 'Disabled'
          pickHostNameFromBackendAddress: false
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', appGatewayName, 'adminAppProbe')
          }
        }
      }
    ]
    httpListeners: [
      {
        name: 'webAppHttpListener'
        properties: {
          frontendIPConfiguration: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendIPConfigurations',
              appGatewayName,
              'appGatewayFrontendIP'
            )
          }
          frontendPort: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendPorts',
              appGatewayName,
              'appGatewayFrontendPort'
            )
          }
          protocol: 'Http'
          hostName: webAppExternalHostName
        }
      }
      {
        name: 'contentAppHttpListener'
        properties: {
          frontendIPConfiguration: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendIPConfigurations',
              appGatewayName,
              'appGatewayFrontendIP'
            )
          }
          frontendPort: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendPorts',
              appGatewayName,
              'appGatewayFrontendPort'
            )
          }
          protocol: 'Http'
          hostName: contentAppExternalHostName
        }
      }
      {
        name: 'adminAppHttpListener'
        properties: {
          frontendIPConfiguration: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendIPConfigurations',
              appGatewayName,
              'appGatewayFrontendIP'
            )
          }
          frontendPort: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendPorts',
              appGatewayName,
              'appGatewayFrontendPort'
            )
          }
          protocol: 'Http'
          hostName: adminAppExternalHostName
        }
      }
    ]
    requestRoutingRules: [
      {
        name: 'webAppRule'
        properties: {
          ruleType: 'Basic'
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', appGatewayName, 'webAppHttpListener')
          }
          backendAddressPool: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendAddressPools',
              appGatewayName,
              'webAppBackendPool'
            )
          }
          backendHttpSettings: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendHttpSettingsCollection',
              appGatewayName,
              'webAppBackendHttpSettings'
            )
          }
        }
      }
      {
        name: 'contentAppRule'
        properties: {
          ruleType: 'Basic'
          httpListener: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/httpListeners',
              appGatewayName,
              'contentAppHttpListener'
            )
          }
          backendAddressPool: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendAddressPools',
              appGatewayName,
              'contentAppBackendPool'
            )
          }
          backendHttpSettings: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendHttpSettingsCollection',
              appGatewayName,
              'contentAppBackendHttpSettings'
            )
          }
        }
      }
      {
        name: 'adminAppRule'
        properties: {
          ruleType: 'Basic'
          httpListener: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/httpListeners',
              appGatewayName,
              'adminAppHttpListener'
            )
          }
          backendAddressPool: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendAddressPools',
              appGatewayName,
              'adminAppBackendPool'
            )
          }
          backendHttpSettings: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendHttpSettingsCollection',
              appGatewayName,
              'adminAppBackendHttpSettings'
            )
          }
        }
      }
    ]
    probes: [
      {
        name: 'webAppProbe'
        properties: {
          protocol: 'Http'
          path: '/'
          host: webAppInternalHostName
          interval: 30
          timeout: 120
          unhealthyThreshold: 3
          pickHostNameFromBackendHttpSettings: false
        }
      }
      {
        name: 'contentAppProbe'
        properties: {
          protocol: 'Http'
          path: '/'
          host: contentAppInternalHostName
          interval: 30
          timeout: 120
          unhealthyThreshold: 3
          pickHostNameFromBackendHttpSettings: false
        }
      }
      {
        name: 'adminAppProbe'
        properties: {
          protocol: 'Http'
          path: '/'
          host: adminAppInternalHostName
          interval: 30
          timeout: 120
          unhealthyThreshold: 3
          pickHostNameFromBackendHttpSettings: false
        }
      }
    ]
    webApplicationFirewallConfiguration: {
      enabled: true
      firewallMode: 'Prevention'
      ruleSetType: 'OWASP'
      ruleSetVersion: '3.0'
      disabledRuleGroups: [
        {
          ruleGroupName: 'REQUEST-920-PROTOCOL-ENFORCEMENT'
          rules: [
            920350
          ]
        }
        {
          ruleGroupName: 'REQUEST-931-APPLICATION-ATTACK-RFI'
          rules: [
            931130
          ]
        }
        {
          ruleGroupName: 'REQUEST-942-APPLICATION-ATTACK-SQLI'
          rules: [
            942130
            942440
          ]
        }
      ]
    }
  }
}

resource appGatewayPublicIP 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: appGatewayPublicIPName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: appGatewayPublicIPDnsPrefix
    }
  }
}

resource cdn 'microsoft.cdn/profiles@2020-09-01' = {
  name: cdnName
  location: location
  sku: {
    name: 'standard_verizon'
  }
}

resource cdnName_cdnWebAppEndpoint 'microsoft.cdn/profiles/endpoints@2020-09-01' = {
  parent: cdn
  name: '${cdnWebAppEndpointName}'
  location: location
  properties: {
    isHttpAllowed: true
    isHttpsAllowed: false
    origins: [
      {
        name: 'contentApp'
        properties: {
          hostName: contentAppExternalHostName
        }
      }
    ]
    isCompressionEnabled: true
    contentTypesToCompress: [
      'text/plain'
      'text/html'
      'text/css'
      'text/javascript'
      'application/x-javascript'
      'application/javascript'
      'application/json'
      'application/xml'
    ]
    optimizationType: 'GeneralWebDelivery'
    originHostHeader: contentAppExternalHostName
  }
}

resource cdnName_cdnStorageEndpoint 'microsoft.cdn/profiles/endpoints@2020-09-01' = {
  parent: cdn
  name: '${cdnStorageEndpointName}'
  location: location
  properties: {
    isHttpAllowed: true
    isHttpsAllowed: true
    origins: [
      {
        name: 'Storage'
        properties: {
          hostName: replace(
            replace(reference(storageAccount.id, '2021-04-01').primaryEndpoints.blob, 'https://', ''),
            '/',
            ''
          )
        }
      }
    ]
    isCompressionEnabled: true
    contentTypesToCompress: [
      'text/plain'
      'text/html'
      'text/css'
      'text/javascript'
      'application/x-javascript'
      'application/javascript'
      'application/json'
      'application/xml'
    ]
    optimizationType: 'GeneralWebDelivery'
    originHostHeader: replace(
      replace(reference(storageAccount.id, '2021-04-01').primaryEndpoints.blob, 'https://', ''),
      '/',
      ''
    )
  }
}

output webAppURL string = 'http://${webAppExternalHostName}'
output adminAppURL string = 'http://${adminAppExternalHostName}'
output adminAppRedirectURL string = 'http://${adminAppExternalHostName}/signin-oidc'
output appGatewayPublicIPFqdn string = reference(appGatewayPublicIP.id, '2020-11-01').dnsSettings.fqdn
