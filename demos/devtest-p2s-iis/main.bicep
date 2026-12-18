@description('Prefix to use for most of the resources.')
param environmentPrefix string = 'DevTest'

@description('Admin username')
param adminUsername string

@description('Admin password')
@secure()
param adminPassword string

@description('size of vm.')
param vmSize string = 'Standard_D2s_v5'

@description('Location for all resources.')
param location string = resourceGroup().location

@description('The IP address range from which VPN clients will receive an IP address when connected. Range specified must not overlap with on-premise network.')
param vpnClientAddressPoolPrefix string = '10.10.8.0/24'

@description('The name of the client root certificate used to authenticate VPN clients. This is a common name used to identify the root cert.')
param clientRootCertName string

@description('Client root certificate data used to authenticate VPN clients.')
param clientRootCertData string

@description('The base URI where artifacts required by this template are located including a trailing \'/\'')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated. Use the defaultValue if the staging location is not secured.')
@secure()
param _artifactsLocationSasToken string = ''

var newStorageAccount_var = '${uniqueString(resourceGroup().id)}store'
var storageAccountType = 'Standard_LRS'
var vnetName = '${environmentPrefix}Vnet'
var vnetAddressPrefix = '10.0.0.0/23'
var gatewaySubnetPrefix = '10.0.1.0/24'
var gatewayPublicIPName = '${environmentPrefix}GatewayPIP'
var gatewayName = '${environmentPrefix}Gateway'
var gatewaySku = 'Basic'
var gatewaySubnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets/', vnetName, 'GatewaySubnet')
var appSubnetName = 'appSubnet'
var appSubnetPrefix = '10.0.0.0/24'
var appSubnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets/', vnetName, appSubnetName)
var nicName = '${environmentPrefix}NIC01'
var vmName = '${environmentPrefix}VM01'
var imagePublisher = 'MicrosoftWindowsServer'
var imageOffer = 'WindowsServer'
var imageSKU = '2022-Datacenter'
var vmExtensionName = 'dscExtension'
var modulesUrl = uri(_artifactsLocation, 'DevTestWebsite.ps1.zip${_artifactsLocationSasToken}')
var configurationFunction = 'DevTestWebsite.ps1\\DevTestWebsite'

resource newStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: newStorageAccount_var
  location: location
  sku: {
    name: storageAccountType
  }
}

resource gatewayPublicIP 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: gatewayPublicIPName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
  }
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
        name: 'GatewaySubnet'
        properties: {
          addressPrefix: gatewaySubnetPrefix
        }
      }
      {
        name: appSubnetName
        properties: {
          addressPrefix: appSubnetPrefix
        }
      }
    ]
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: nicName
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: appSubnetRef
          }
        }
      }
    ]
  }
  dependsOn: [
    vnet
  ]
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: vmName
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: {
        publisher: imagePublisher
        offer: imageOffer
        sku: imageSKU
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
          id: nic.id
        }
      ]
    }
  }
  dependsOn: [
    newStorageAccount
  ]
}

resource vmName_vmExtension 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: '${vmExtensionName}'
  location: location
  properties: {
    publisher: 'Microsoft.Powershell'
    type: 'DSC'
    typeHandlerVersion: '2.19'
    autoUpgradeMinorVersion: true
    settings: {
      ModulesUrl: modulesUrl
      ConfigurationFunction: configurationFunction
      Properties: {
        MachineName: vmName
      }
    }
  }
}

resource gateway 'Microsoft.Network/virtualNetworkGateways@2024-01-01' = {
  name: gatewayName
  location: location
  properties: {
    ipConfigurations: [
      {
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: gatewaySubnetRef
          }
          publicIPAddress: {
            id: gatewayPublicIP.id
          }
        }
        name: 'vnetGatewayConfig'
      }
    ]
    sku: {
      name: gatewaySku
      tier: gatewaySku
    }
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    enableBgp: 'false'
    vpnClientConfiguration: {
      vpnClientAddressPool: {
        addressPrefixes: [
          vpnClientAddressPoolPrefix
        ]
      }
      vpnClientRootCertificates: [
        {
          name: clientRootCertName
          properties: {
            publicCertData: clientRootCertData
          }
        }
      ]
    }
  }
  dependsOn: [
    vnet
  ]
}
