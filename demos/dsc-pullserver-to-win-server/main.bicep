@description('The admin user name for the VM created.')
param adminUsername string

@description('The admin password for the VM created.')
@secure()
param adminPassword string

@description('The machine type for the server vm.')
param vmSize string = 'Standard_D2s_v5'

@description('The name of the Windows vm.')
param dscPullSrvName string

@description('The name of the public ip address')
param dscPullIPDnsName string

@description('The base URI where artifacts required by this template are located including a trailing \'/\'')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated. Use the defaultValue if the staging location is not secured.')
@secure()
param _artifactsLocationSasToken string = ''

@description('Location for all resources.')
param location string = resourceGroup().location

var VirtualNetworkPrefix = '10.0.0.0/16'
var VirtualNetworkSubnet1Name = 'Subnet-1'
var VirtualNetworkSubnet1Prefix = '10.0.0.0/24'
var VirtualNetworkSubnet2Name = 'Subnet-2'
var VirtualNetworkSubnet2Prefix = '10.0.1.0/24'
var dscPullSrvSubnetRef = resourceId(
  'Microsoft.Network/virtualNetworks/subnets',
  'dscVirtualNetwork',
  VirtualNetworkSubnet1Name
)
var dscPullSrvNicName = 'dscNetworkInterface'
var dscPullIPName = 'dscPublicIPAddress'
var deployDSCPullServerConfigurationFile = uri(
  _artifactsLocation,
  'ConfigurePullServer.ps1.zip${_artifactsLocationSasToken}'
)
var deployDSCPullServerConfigurationFunction = 'ConfigurePullServer.ps1\\ConfigurePullServer'
var windowsOSVersion = '2022-Datacenter'
var imagePublisher = 'MicrosoftWindowsServer'
var imageOffer = 'WindowsServer'
var networkSecurityGroupName = 'default-NSG'

resource networkSecurityGroup 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: networkSecurityGroupName
  location: location
  properties: {
    securityRules: [
      {
        name: 'default-allow-80'
        properties: {
          priority: 1000
          access: 'Allow'
          direction: 'Inbound'
          destinationPortRange: '80'
          protocol: 'Tcp'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'default-allow-3389'
        properties: {
          priority: 1001
          access: 'Allow'
          direction: 'Inbound'
          destinationPortRange: '3389'
          protocol: 'Tcp'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource dscVirtualNetwork 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: 'dscVirtualNetwork'
  location: location
  tags: {
    displayName: 'VirtualNetwork'
  }
  properties: {
    addressSpace: {
      addressPrefixes: [
        VirtualNetworkPrefix
      ]
    }
    subnets: [
      {
        name: VirtualNetworkSubnet1Name
        properties: {
          addressPrefix: VirtualNetworkSubnet1Prefix
          networkSecurityGroup: {
            id: networkSecurityGroup.id
          }
        }
      }
      {
        name: VirtualNetworkSubnet2Name
        properties: {
          addressPrefix: VirtualNetworkSubnet2Prefix
        }
      }
    ]
  }
}

resource dscPullSrvNic 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: dscPullSrvNicName
  location: location
  tags: {
    displayName: 'dscPullSrvNic'
  }
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAddress: '10.0.0.5'
          privateIPAllocationMethod: 'Static'
          subnet: {
            id: dscPullSrvSubnetRef
          }
          publicIPAddress: {
            id: dscPullIP.id
          }
        }
      }
    ]
  }
  dependsOn: [
    dscVirtualNetwork
  ]
}

resource dscPullSrv 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: dscPullSrvName
  location: location
  tags: {
    displayName: 'dscPullSrv'
  }
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: dscPullSrvName
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: {
        publisher: imagePublisher
        offer: imageOffer
        sku: windowsOSVersion
        version: 'latest'
      }
      osDisk: {
        name: '${dscPullSrvName}_OSDisk'
        caching: 'ReadWrite'
        createOption: 'FromImage'
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: dscPullSrvNic.id
        }
      ]
    }
  }
}

resource dscPullSrvName_deployDSCPullServer 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: dscPullSrv
  name: 'deployDSCPullServer'
  location: location
  tags: {
    displayName: 'deployDSCPullServer'
  }
  properties: {
    publisher: 'Microsoft.Powershell'
    type: 'DSC'
    typeHandlerVersion: '2.19'
    autoUpgradeMinorVersion: true
    settings: {
      modulesUrl: deployDSCPullServerConfigurationFile
      configurationFunction: deployDSCPullServerConfigurationFunction
    }
  }
}

resource dscPullIP 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: dscPullIPName
  location: location
  tags: {
    displayName: 'dscPullIP'
  }
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: dscPullIPDnsName
    }
  }
}
