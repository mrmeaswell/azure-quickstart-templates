@description('Resource Group Location.')
param location string = resourceGroup().location

@description('URL of the LANSA MSI which will be installed on each virtual machine.')
param msiURL string

@description('Size of the Virtual Machines in the Virtual Machine Scale Set.')
param virtualMachineSize string = 'Standard_B4ms'

@description('Size of the Virtual Machine which manages the database.')
param dbVirtualMachineSize string = 'Standard_B2ms'

@description('String used as a base for naming resources. Must be 3-61 characters in length and globally unique across Azure. A hash is prepended to this string for some resources, and resource-specific information is appended. Some identifiers use precisely 9 characters from this name and so it can be useful to use exactly 9. The template pads it out or truncates it as necessary to make it 9 characters long where required.')
@minLength(3)
@maxLength(61)
param stackName string

@description('Application Gateway SKU Tier')
@allowed([
  'Standard'
  'WAF'
])
param applicationGatewaySkuTier string = 'Standard'

@description('Application Gateway SKU Name')
@allowed([
  'Standard_Small'
  'Standard_Medium'
  'Standard_Large'
  'WAF_Medium'
  'WAF_Large'
  'WAF_v2'
])
param applicationGatewaySkuName string = 'Standard_Medium'

@description('Number of Application Gateway instances')
param applicationGatewayCapacity int = 2

@description('Base 64 encoded String representing the SSL certificate')
param certificateBase64Encoded string

@description('SSL certificate password')
@secure()
param certificatePassword string

@description('Minimum number of Virtual Machine instances (1 or more).')
@minValue(1)
@maxValue(100)
param minimumInstanceCount int = 1

@description('Maximum number of Virtual Machine instances (100 or less).')
@minValue(1)
@maxValue(100)
param maximumInstanceCount int = 100

@description('Determines whether a new SQL database should be provisioned or to use an existing database. Parameters which are relevant to choosing \'new\' are prefixed \'New DB\'. Parameters which are relevant to choosing \'existing\' are prefixed \'Existing DB\'.')
@allowed([
  'new'
  'existing'
])
param databaseNewOrExisting string = 'new'

@description('Existing DB. Refer to LANSA documentation for an explanation of each Database Type and the supported versions of the database servers. DO NOT CHANGE THIS IF CREATING A NEW DATABASE. IT MUST BE SET TO SQLAZURE.')
@allowed([
  'MSSQLS'
  'SQLAZURE'
  'MYSQL'
])
param databaseType string = 'SQLAZURE'

@description('Existing DB. The name of the existing Database Server to connect to. If the name has /MSSQLSERVER appended, omit it.')
param databaseServerName string = 'lansa'

@description('The name of the new database to create or name of the existing database to connect to.')
param databaseName string = 'lansa'

@description('The admin user of the Azure SQL Database')
param databaseLogin string

@description('The password of the admin user of the Azure SQL Database')
@secure()
param databaseLoginPassword string

@description('New DB. The new database collation for governing the proper use of characters.')
param collation string = 'SQL_Latin1_General_CP1_CI_AS'

@description('New DB. The type of database to create.')
@allowed([
  'Basic'
  'Standard'
  'Premium'
])
param edition string = 'Standard'

@description('New DB. Describes the performance level for Edition')
@allowed([
  'Basic'
  'S0'
  'S1'
  'S2'
  'S3'
  'S4'
  'S6'
  'S7'
  'S9'
  'S12'
  'P1'
  'P2'
  'P4'
  'P6'
  'P11'
  'P15'
])
param requestedServiceObjectiveName string = 'S2'

@description('New DB. The maximum size, in bytes, for the new database')
param maxSizeBytes string = '1073741824'

@description('Admin username on all VMs.')
param adminUsername string

@description('Admin password on all VMs.')
@secure()
param adminPassword string

@description('Web Server username on all VMs. This must be different to the Admin Username.')
param webUsername string

@description('Web Server password on all VMs.')
@secure()
param webPassword string

@description('The maximum number of LANSA jobs to run on each Web Server. Setting triggerWebConfig will cause this value to be updated.')
param webServerMaxConnect string = '20'

@description('Install the MSI: Set this to 1 to execute an MSI install. Usually set to 0 when updating the stack')
param installMSI string = '0'

@description('Update Stack: Set this to 1 to execute an MSI Upgrade. Obtains the specified MSI and installs it. Ensure the LansaMSI parameter is set correctly. If the LansaMSI parameter is not different a repair will be performed')
param updateMSI string = '0'

@description('Uninstall the MSI: Set this to 1 to uninstall the MSI. The MSI used to uninstall, is the last one that was installed. It is called c:\\lansa\\MyApp.msi')
param uninstallMSI string = '0'

@description('Update Stack: Set this to 1 to update the web configuration')
param triggerWebConfig string = '0'

@description('The offer of the image. Allowed values: lansa-scalable-license, lansa-scalable-license-preview')
@allowed([
  'lansa-scalable-license'
  'lansa-scalable-license-preview'
])
param imageOffer string = 'lansa-scalable-license'

@description('Git Branch')
param gitBranch string = 'support/L4W14200_scalable'

@description('Switch tracing on. Allowed values Y or N')
@allowed([
  'Y'
  'N'
])
param trace string = 'N'

@description('Re-run licensing. It is unlikely that this parameter needs to be used')
param fixLicense string = '0'

var isNewDatabase = (databaseNewOrExisting == 'new')
var namingInfix_var = toLower(substring(concat(stackName, uniqueString(resourceGroup().id)), 0, 9))
var longNamingInfix = toLower(stackName)
var dblongNamingInfix = toLower('db${stackName}')
var aglongNamingInfix = toLower('ag${stackName}')
var dbvmssName = toLower(substring('db${stackName}${uniqueString(resourceGroup().id)}', 0, 9))
var addressPrefix = '10.0.0.0/16'
var subnetPrefix = '10.0.0.0/24'
var virtualNetworkName = '${namingInfix_var}vnet'
var publicIPAddressName = '${namingInfix_var}pip'
var dbpublicIPAddressName = '${namingInfix_var}dbpip'
var subnetName = '${namingInfix_var}subnet'
var loadBalancerName = '${namingInfix_var}lb'
var lbFrontEndName = 'LoadBalancerFrontEnd'
var lbProbeName = 'LoadBalancerProbe'
var dbloadBalancerName = '${namingInfix_var}dblb'
var dblbFrontEndName = 'dbLoadBalancerFrontEnd'
var dblbProbeName = 'dbLoadBalancerProbe'
var publicIPAddressID = publicIPAddress.id
var dbpublicIPAddressID = dbpublicIPAddress.id
var natPoolName = '${namingInfix_var}natpool'
var bePoolName = '${namingInfix_var}bepool'
var dbbePoolName = '${namingInfix_var}dbbepool'
var natStartPort = 50000
var natEndPort = 50119
var natBackendPort = 3389
var nicName = '${namingInfix_var}nic'
var ipConfigName = '${namingInfix_var}ipconfig'
var frontEndIPConfigID = resourceId(
  'Microsoft.Network/loadBalancers/frontendIPConfigurations',
  loadBalancerName,
  lbFrontEndName
)
var imagePublisher = 'lansa'
var imageSku = 'lansa-scalable-license-14-2'
var osType = {
  publisher: imagePublisher
  offer: imageOffer
  sku: imageSku
  version: 'latest'
}
var imageReference = osType
var sqlserverName = '${namingInfix_var}sqlserver'
var gitRepo = 'https://raw.githubusercontent.com/robe070/cookbooks/'
var gitRefreshName = 'git-pull.ps1'
var gitRefreshUri = '${gitRepo}${gitBranch}/scripts/${gitRefreshName}'
var q = '\''
var agPublicIPAddressName = '${namingInfix_var}-agpip'
var agPublicIPAddressID = agPublicIPAddress.id
var agSubnetPrefix = '10.0.1.0/24'
var agSubnetName = '${namingInfix_var}-agsubnet'
var agSubnetID = resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, agSubnetName)
var agName = '${namingInfix_var}-ag'
var agHttpListenerName = 'appGatewayHttpListener'
var agFrontendIPName = 'appGatewayFrontendIP'
var agFrontendPortName = 'appGatewayFrontendPort'
var agSslCertName = 'appGatewaySslCert'
var agBackendHttpSettingsName = 'appGatewayBackendHttpSettings'
var agBackendAddressPoolName = '${namingInfix_var}-agpool'

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: virtualNetworkName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        addressPrefix
      ]
    }
    subnets: [
      {
        name: subnetName
        properties: {
          addressPrefix: subnetPrefix
        }
      }
      {
        name: agSubnetName
        properties: {
          addressPrefix: agSubnetPrefix
        }
      }
    ]
  }
}

resource publicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: longNamingInfix
    }
  }
}

resource loadBalancer 'Microsoft.Network/loadBalancers@2024-01-01' = {
  name: loadBalancerName
  location: location
  properties: {
    frontendIPConfigurations: [
      {
        name: lbFrontEndName
        properties: {
          publicIPAddress: {
            id: publicIPAddressID
          }
        }
      }
    ]
    backendAddressPools: [
      {
        name: bePoolName
      }
    ]
    inboundNatPools: [
      {
        name: natPoolName
        properties: {
          frontendIPConfiguration: {
            id: frontEndIPConfigID
          }
          protocol: 'Tcp'
          frontendPortRangeStart: natStartPort
          frontendPortRangeEnd: natEndPort
          backendPort: natBackendPort
        }
      }
    ]
    loadBalancingRules: [
      {
        name: 'lbrule'
        properties: {
          frontendIPConfiguration: {
            id: frontEndIPConfigID
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', loadBalancerName, bePoolName)
          }
          probe: {
            id: resourceId('Microsoft.Network/loadBalancers/probes', loadBalancerName, lbProbeName)
          }
          protocol: 'Tcp'
          loadDistribution: 'SourceIP'
          frontendPort: 80
          backendPort: 80
          idleTimeoutInMinutes: 15
        }
      }
    ]
    probes: [
      {
        name: lbProbeName
        properties: {
          protocol: 'Http'
          port: 80
          intervalInSeconds: 15
          numberOfProbes: 2
          requestPath: 'cgi-bin/probe'
        }
      }
    ]
  }
}

resource dbpublicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: dbpublicIPAddressName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: dblongNamingInfix
    }
  }
}

resource dbloadBalancer 'Microsoft.Network/loadBalancers@2024-01-01' = {
  name: dbloadBalancerName
  location: location
  properties: {
    frontendIPConfigurations: [
      {
        name: dblbFrontEndName
        properties: {
          publicIPAddress: {
            id: dbpublicIPAddressID
          }
        }
      }
    ]
    backendAddressPools: [
      {
        name: dbbePoolName
      }
    ]
    loadBalancingRules: [
      {
        name: 'lbrule'
        properties: {
          frontendIPConfiguration: {
            id: resourceId(
              'Microsoft.Network/loadBalancers/frontendIPConfigurations',
              dbloadBalancerName,
              dblbFrontEndName
            )
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', dbloadBalancerName, dbbePoolName)
          }
          probe: {
            id: resourceId('Microsoft.Network/loadBalancers/probes', dbloadBalancerName, dblbProbeName)
          }
          protocol: 'Tcp'
          loadDistribution: 'SourceIP'
          frontendPort: 50000
          backendPort: 3389
          idleTimeoutInMinutes: 15
        }
      }
    ]
    probes: [
      {
        name: dblbProbeName
        properties: {
          protocol: 'Tcp'
          port: 3389
          intervalInSeconds: 15
          numberOfProbes: 2
        }
      }
    ]
  }
}

resource dbvmss 'Microsoft.Compute/virtualMachineScaleSets@2024-03-01' = {
  name: dbvmssName
  location: location
  sku: {
    name: dbVirtualMachineSize
    tier: 'Standard'
    capacity: 1
  }
  plan: {
    name: imageSku
    product: imageOffer
    publisher: imagePublisher
  }
  properties: {
    overprovision: false
    upgradePolicy: {
      mode: 'Automatic'
    }
    virtualMachineProfile: {
      storageProfile: {
        osDisk: {
          caching: 'ReadOnly'
          createOption: 'FromImage'
        }
        imageReference: imageReference
      }
      osProfile: {
        computerNamePrefix: dbvmssName
        adminUsername: adminUsername
        adminPassword: adminPassword
        windowsConfiguration: {
          provisionVMAgent: true
        }
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          {
            name: 'db${nicName}'
            properties: {
              primary: true
              ipConfigurations: [
                {
                  name: 'db${ipConfigName}'
                  properties: {
                    subnet: {
                      id: resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, subnetName)
                    }
                    loadBalancerBackendAddressPools: [
                      {
                        id: resourceId(
                          'Microsoft.Network/loadBalancers/backendAddressPools',
                          dbloadBalancerName,
                          dbbePoolName
                        )
                      }
                    ]
                  }
                }
              ]
            }
          }
        ]
      }
      extensionProfile: {
        extensions: [
          {
            name: 'FirstInstall'
            properties: {
              publisher: 'Microsoft.Compute'
              type: 'CustomScriptExtension'
              typeHandlerVersion: '1.9'
              autoUpgradeMinorVersion: true
              forceUpdateTag: concat(
                installMSI,
                updateMSI,
                triggerWebConfig,
                uninstallMSI,
                fixLicense,
                trace,
                gitBranch
              )
              settings: {
                fileUris: [
                  gitRefreshUri
                ]
              }
              protectedSettings: {
                commandToExecute: 'powershell -NoProfile -ExecutionPolicy unrestricted -command "& {pushd;./${gitRefreshName} ${gitBranch};popd;pushd;c:\\lansa\\scripts\\azure-custom-script.ps1 -server_name ${q}${(isNewDatabase?sqlserver.properties.fullyQualifiedDomainName:databaseServerName)}${q} -DBUT ${q}${databaseType}${q} -dbname ${q}${databaseName}${q} -dbuser ${q}${databaseLogin}${q} -dbpassword ${q}${databaseLoginPassword}${q} -webuser ${q}${webUsername}${q} -webpassword ${q}${webPassword}${q} -MSIuri ${q}${msiURL}${q} -maxconnections ${q}${webServerMaxConnect}${q} -trace ${q}${trace}${q} -installMSI ${q}${installMSI}${q} -updateMSI ${q}${updateMSI}${q} -triggerWebConfig ${q}${triggerWebConfig}${q} -UninstallMSI ${q}${uninstallMSI}${q} -fixLicense ${q}${fixLicense}${q};if ($LASTEXITCODE -ne 0) {Write-Error ("MSI Install failed");exit $LASTEXITCODE}; exit 0;popd;}"'
              }
            }
          }
        ]
      }
    }
  }
  dependsOn: [
    loadBalancer
    virtualNetwork

    sqlserverName_database
    ag
  ]
}

resource namingInfix 'Microsoft.Compute/virtualMachineScaleSets@2024-03-01' = {
  name: namingInfix_var
  location: location
  sku: {
    name: virtualMachineSize
    tier: 'Standard'
    capacity: minimumInstanceCount
  }
  plan: {
    name: imageSku
    product: imageOffer
    publisher: imagePublisher
  }
  properties: {
    overprovision: false
    upgradePolicy: {
      mode: 'Automatic'
    }
    virtualMachineProfile: {
      storageProfile: {
        osDisk: {
          caching: 'ReadOnly'
          createOption: 'FromImage'
        }
        imageReference: imageReference
      }
      osProfile: {
        computerNamePrefix: namingInfix_var
        adminUsername: adminUsername
        adminPassword: adminPassword
        windowsConfiguration: {
          provisionVMAgent: true
        }
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          {
            name: nicName
            properties: {
              primary: true
              ipConfigurations: [
                {
                  name: ipConfigName
                  properties: {
                    subnet: {
                      id: resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, subnetName)
                    }
                    loadBalancerBackendAddressPools: [
                      {
                        id: resourceId(
                          'Microsoft.Network/loadBalancers/backendAddressPools',
                          loadBalancerName,
                          bePoolName
                        )
                      }
                    ]
                    loadBalancerInboundNatPools: [
                      {
                        id: resourceId('Microsoft.Network/loadBalancers/inboundNatPools', loadBalancerName, natPoolName)
                      }
                    ]
                    applicationGatewayBackendAddressPools: [
                      {
                        id: resourceId(
                          'Microsoft.Network/applicationGateways/backendAddressPools',
                          agName,
                          agBackendAddressPoolName
                        )
                      }
                    ]
                  }
                }
              ]
            }
          }
        ]
      }
      extensionProfile: {
        extensions: [
          {
            name: 'MainInstall'
            properties: {
              publisher: 'Microsoft.Compute'
              type: 'CustomScriptExtension'
              typeHandlerVersion: '1.9'
              autoUpgradeMinorVersion: true
              forceUpdateTag: concat(
                installMSI,
                updateMSI,
                triggerWebConfig,
                uninstallMSI,
                fixLicense,
                trace,
                gitBranch
              )
              settings: {
                fileUris: [
                  gitRefreshUri
                ]
              }
              protectedSettings: {
                commandToExecute: 'powershell -NoProfile -ExecutionPolicy unrestricted -command "& {pushd;./${gitRefreshName} ${gitBranch};popd;pushd;c:\\lansa\\scripts\\azure-custom-script.ps1 -SUDB "0" -server_name ${q}${(isNewDatabase?sqlserver.properties.fullyQualifiedDomainName:databaseServerName)}${q} -DBUT ${q}${databaseType}${q} -dbname ${q}${databaseName}${q} -dbuser ${q}${databaseLogin}${q} -dbpassword ${q}${databaseLoginPassword}${q} -webuser ${q}${webUsername}${q} -webpassword ${q}${webPassword}${q} -MSIuri ${q}${msiURL}${q} -maxconnections ${q}${webServerMaxConnect}${q} -trace ${q}${trace}${q} -installMSI ${q}${installMSI}${q} -updateMSI ${q}${updateMSI}${q} -triggerWebConfig ${q}${triggerWebConfig}${q} -UninstallMSI ${q}${uninstallMSI}${q} -fixLicense ${q}${fixLicense}${q};if ($LASTEXITCODE -ne 0) {Write-Error ("MSI Install failed");exit $LASTEXITCODE}; exit 0;popd;}"'
              }
            }
          }
        ]
      }
    }
  }
  dependsOn: [
    loadBalancer
    virtualNetwork

    sqlserverName_database
    dbvmss
  ]
}

resource autoscalehost 'Microsoft.Insights/autoscaleSettings@2015-04-01' = {
  name: 'autoscalehost'
  location: location
  properties: {
    name: 'autoscalehost'
    targetResourceUri: namingInfix.id
    enabled: true
    profiles: [
      {
        name: 'Profile1'
        capacity: {
          minimum: minimumInstanceCount
          maximum: maximumInstanceCount
          default: minimumInstanceCount
        }
        rules: [
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricResourceUri: namingInfix.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT5M'
              timeAggregation: 'Average'
              operator: 'GreaterThan'
              threshold: json('60')
            }
            scaleAction: {
              direction: 'Increase'
              type: 'PercentChangeCount'
              value: '10'
              cooldown: 'PT20M'
            }
          }
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricResourceUri: namingInfix.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT5M'
              timeAggregation: 'Average'
              operator: 'LessThan'
              threshold: json('30')
            }
            scaleAction: {
              direction: 'Decrease'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT20M'
            }
          }
        ]
      }
    ]
  }
}

resource Microsoft_Insights_autoscaleSettings_dbvmss 'Microsoft.Insights/autoscaleSettings@2015-04-01' = {
  name: dbvmssName
  location: location
  properties: {
    name: dbvmssName
    targetResourceUri: dbvmss.id
    enabled: true
    profiles: [
      {
        name: 'Single Fixed Instance'
        capacity: {
          minimum: '1'
          maximum: '1'
          default: '1'
        }
      }
    ]
  }
}

resource agPublicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: agPublicIPAddressName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: aglongNamingInfix
    }
  }
}

resource ag 'Microsoft.Network/applicationGateways@2024-01-01' = {
  name: agName
  location: location
  properties: {
    sku: {
      tier: applicationGatewaySkuTier
      name: applicationGatewaySkuName
      capacity: applicationGatewayCapacity
    }
    sslCertificates: [
      {
        name: agSslCertName
        properties: {
          data: certificateBase64Encoded
          password: certificatePassword
        }
      }
    ]
    gatewayIPConfigurations: [
      {
        name: 'appGatewayIpConfig'
        properties: {
          subnet: {
            id: agSubnetID
          }
        }
      }
    ]
    frontendIPConfigurations: [
      {
        name: agFrontendIPName
        properties: {
          publicIPAddress: {
            id: agPublicIPAddressID
          }
        }
      }
    ]
    frontendPorts: [
      {
        name: agFrontendPortName
        properties: {
          port: 443
        }
      }
    ]
    backendAddressPools: [
      {
        name: agBackendAddressPoolName
      }
    ]
    backendHttpSettingsCollection: [
      {
        name: agBackendHttpSettingsName
        properties: {
          port: 80
          protocol: 'Http'
          cookieBasedAffinity: 'Enabled'
          requestTimeout: 120
        }
      }
    ]
    httpListeners: [
      {
        name: agHttpListenerName
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/applicationgateways/frontendIPConfigurations', agName, agFrontendIPName)
          }
          frontendPort: {
            id: resourceId('Microsoft.Network/applicationgateways/frontendPorts', agName, agFrontendPortName)
          }
          protocol: 'Https'
          sslCertificate: {
            id: resourceId('Microsoft.Network/applicationgateways/sslCertificates', agName, agSslCertName)
          }
        }
      }
    ]
    requestRoutingRules: [
      {
        name: 'rule1'
        properties: {
          ruleType: 'Basic'
          httpListener: {
            id: resourceId('Microsoft.Network/applicationgateways/httpListeners', agName, agHttpListenerName)
          }
          backendAddressPool: {
            id: resourceId(
              'Microsoft.Network/applicationgateways/backendAddressPools',
              agName,
              agBackendAddressPoolName
            )
          }
          backendHttpSettings: {
            id: resourceId(
              'Microsoft.Network/applicationgateways/backendHttpSettingsCollection',
              agName,
              agBackendHttpSettingsName
            )
          }
        }
      }
    ]
  }
  dependsOn: [
    virtualNetwork
  ]
}

resource sqlserver 'Microsoft.Sql/servers@2023-08-01' = if (databaseNewOrExisting == 'new') {
  name: sqlserverName
  location: location
  tags: {
    displayName: 'SqlServer'
  }
  properties: {
    administratorLogin: databaseLogin
    administratorLoginPassword: databaseLoginPassword
    version: '12.0'
  }
  dependsOn: [
    loadBalancer
    virtualNetwork
  ]
}

resource sqlserverName_database 'Microsoft.Sql/servers/databases@2023-08-01' = if (databaseNewOrExisting == 'new') {
  parent: sqlserver
  name: '${databaseName}'
  location: location
  tags: {
    displayName: 'Database'
  }
  properties: {
    edition: edition
    collation: collation
    maxSizeBytes: maxSizeBytes
    requestedServiceObjectiveName: requestedServiceObjectiveName
  }
}

resource sqlserverName_AllowAllIps 'Microsoft.Sql/servers/firewallRules@2023-08-01' = if (databaseNewOrExisting == 'new') {
  parent: sqlserver
  location: location
  name: 'AllowAllIps'
  properties: {
    endIpAddress: '0.0.0.0'
    startIpAddress: '0.0.0.0'
  }
}

output dbServerName string = (isNewDatabase ? sqlserver.properties.fullyQualifiedDomainName : databaseServerName)
output dbName string = databaseName
output lbFqdn string = 'https://${agPublicIPAddress.properties.dnsSettings.fqdn}'
output dbrdpAddress string = '${dbpublicIPAddress.properties.dnsSettings.fqdn}:50000'
output rdpAddress string = '${publicIPAddress.properties.dnsSettings.fqdn}:50000'
