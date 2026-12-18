@description('Admin username for the Octopus Deploy Virtual Machine.')
param vmAdminUsername string = 'octoadmin'

@description('Admin password for the Octopus Deploy Virtual Machine.')
@secure()
param vmAdminPassword string

@description('Unique DNS Name used to access the Octopus Deploy server via HTTP or RDP.')
param networkDnsName string

@description('Unique DNS Name for the SQL DB Server that will hold the Octopus Deploy data.')
param sqlServerName string

@description('Admin username for the Octopus Deploy SQL DB Server.')
param sqlAdminUsername string = 'sqladmin'

@description('Admin password for the Octopus Deploy SQL DB Server.')
@secure()
param sqlAdminPassword string

@description('The base URI where artifacts required by this template are located including a trailing \'/\'')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated. Use the defaultValue if the staging location is not secured.')
@secure()
param _artifactsLocationSasToken string = ''

@description('Admin password for the Octopus Deploy web application.')
param vmSize string = 'Standard_D2s_v5'

@description('Admin password for the Octopus Deploy web application.')
param vmName string

@description('Admin password for the Octopus Deploy web application.')
param location string = resourceGroup().location

var storageAccountName = '${uniqueString(resourceGroup().id)}storage'
var vmImagePublisher = 'MicrosoftWindowsServer'
var vmImageOffer = 'WindowsServer'
var vmWindowsOSVersion = '2022-Datacenter'
var networkNicName = 'OctopusDeployNIC'
var networkAddressPrefix = '10.0.0.0/16'
var networkSubnetName = 'OctopusDeploySubnet'
var networkSubnetPrefix = '10.0.0.0/24'
var networkPublicIPAddressName = 'OctopusDeployPublicIP'
var networkPublicIPAddressType = 'Dynamic'
var networkVNetName = 'OctopusDeployVNET'
var networkSubnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets', networkVNetName, networkSubnetName)
var sqlDbName = 'OctopusDeploy'
var sqlDbEdition = 'Standard'
var sqlDbCollation = 'SQL_Latin1_General_CP1_CI_AS'
var sqlDbMaxSizeBytes = '268435456000'
var sqldbEditionPerformanceLevel = '1B1EBD4D-D903-4BAA-97F9-4EA675F5E928'

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'Storage'
  tags: {
    env: 'trial'
    vendor: 'Octopus Deploy'
  }
  properties: {}
}

resource networkPublicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: networkPublicIPAddressName
  location: location
  tags: {
    env: 'trial'
    vendor: 'Octopus Deploy'
  }
  properties: {
    publicIPAllocationMethod: networkPublicIPAddressType
    dnsSettings: {
      domainNameLabel: networkDnsName
    }
  }
}

resource networkVNet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: networkVNetName
  location: location
  tags: {
    env: 'trial'
    vendor: 'Octopus Deploy'
  }
  properties: {
    addressSpace: {
      addressPrefixes: [
        networkAddressPrefix
      ]
    }
    subnets: [
      {
        name: networkSubnetName
        properties: {
          addressPrefix: networkSubnetPrefix
        }
      }
    ]
  }
}

resource networkNic 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: networkNicName
  location: location
  tags: {
    env: 'trial'
    vendor: 'Octopus Deploy'
  }
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: networkPublicIPAddress.id
          }
          subnet: {
            id: networkSubnetRef
          }
        }
      }
    ]
  }
  dependsOn: [
    networkVNet
  ]
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  tags: {
    env: 'trial'
    vendor: 'Octopus Deploy'
  }
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: vmName
      adminUsername: vmAdminUsername
      adminPassword: vmAdminPassword
    }
    storageProfile: {
      imageReference: {
        publisher: vmImagePublisher
        offer: vmImageOffer
        sku: vmWindowsOSVersion
        version: 'latest'
      }
      osDisk: {
        name: '${vmName}_OSDisk'
        caching: 'ReadWrite'
        createOption: 'FromImage'
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: networkNic.id
        }
      ]
    }
  }
  dependsOn: [
    storageAccount
  ]
}

resource vmName_OctopusDeployInstaller 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'OctopusDeployInstaller'
  location: location
  properties: {
    publisher: 'Microsoft.Compute'
    type: 'CustomScriptExtension'
    typeHandlerVersion: '1.3'
    autoUpgradeMinorVersion: true
    settings: {
      fileUris: [
        uri(_artifactsLocation, 'Install-OctopusDeploy.ps1${_artifactsLocationSasToken}')
      ]
      commandToExecute: 'powershell.exe -File Install-OctopusDeploy.ps1'
    }
  }
  dependsOn: [
    sqlServerName_sqlDb
  ]
}

resource sqlServer 'Microsoft.Sql/servers@2023-08-01' = {
  name: sqlServerName
  location: location
  tags: {
    env: 'trial'
    vendor: 'Octopus Deploy'
  }
  properties: {
    version: '12.0'
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
  }
}

resource sqlServerName_sqlDb 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: sqlServer
  name: '${sqlDbName}'
  location: location
  tags: {
    env: 'trial'
    vendor: 'Octopus Deploy'
  }
  properties: {
    edition: sqlDbEdition
    collation: sqlDbCollation
    maxSizeBytes: sqlDbMaxSizeBytes
    requestedServiceObjectiveId: sqldbEditionPerformanceLevel
  }
}

resource sqlServerName_AllowAllWindowsAzureIps 'Microsoft.Sql/servers/firewallrules@2023-08-01' = {
  parent: sqlServer
  location: location
  name: 'AllowAllWindowsAzureIps'
  properties: {
    endIpAddress: '0.0.0.0'
    startIpAddress: '0.0.0.0'
  }
}

output octopusServerName string = networkPublicIPAddress.properties.dnsSettings.fqdn
output sqlServerName string = sqlServer.properties.fullyQualifiedDomainName
