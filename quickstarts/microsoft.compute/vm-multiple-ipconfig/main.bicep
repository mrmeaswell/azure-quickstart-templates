@description('Admin username')
param adminUsername string

@description('Admin password')
@secure()
param adminPassword string

@description('DNS for PublicIPAddressName1')
param dnsLabelPrefix string

@description('DNS for PublicIPAddressName2')
param dnsLabelPrefix1 string

@description('The Windows/Linux version for the VM. This will pick a fully patched image of this given Windows/Linux version.')
@allowed([
  '2012-Datacenter'
  '2022-Datacenter'
  '2016-Nano-Server'
  '2016-Datacenter-with-Containers'
  '2022-Datacenter'
  '22_04-lts-gen2'
  '7.2'
])
param OSVersion string

@description('The Windows/Linux image publisher for the selected VM. ')
@allowed([
  'Canonical'
  'MicrosoftWindowsServer'
  'RedHat'
])
param imagePublisher string

@description('The Windows/Linux image for the selected VM. ')
@allowed([
  '0001-com-ubuntu-server-jammy'
  'RHEL'
  'WindowsServer'
])
param imageOffer string

@description('description')
param vmSize string = 'Standard_D2s_v5'

@description('Location for all resources.')
param location string = resourceGroup().location

var addressPrefix = '10.0.0.0/16'
var subnetName = 'mySubnet'
var subnetPrefix = '10.0.0.0/24'
var publicIPAddressType = 'Static'
var publicIPAddressType2 = 'Static'
var nicName = 'myNic1'
var vnetName = 'myVNet1'
var publicIPAddressName = 'myPublicIP'
var publicIPAddressName2 = 'myPublicIP2'
var vmName = 'myVM1'
var subnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, subnetName)
var networkSecurityGroupName = 'default-NSG'

resource publicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName
  location: location
  properties: {
    publicIPAllocationMethod: publicIPAddressType
    dnsSettings: {
      domainNameLabel: dnsLabelPrefix
    }
  }
}

resource publicIPAddress2 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName2
  location: location
  properties: {
    publicIPAllocationMethod: publicIPAddressType2
    dnsSettings: {
      domainNameLabel: dnsLabelPrefix1
    }
  }
}

resource networkSecurityGroup 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: networkSecurityGroupName
  location: location
  properties: {
    securityRules: [
      {
        name: 'default-allow-22'
        properties: {
          priority: 1000
          access: 'Allow'
          direction: 'Inbound'
          destinationPortRange: '22'
          protocol: 'Tcp'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: vnetName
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
          networkSecurityGroup: {
            id: networkSecurityGroup.id
          }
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
        name: 'IPConfig-1'
        properties: {
          primary: true
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: publicIPAddress.id
          }
          subnet: {
            id: subnetRef
          }
        }
      }
      {
        name: 'IPConfig-2'
        properties: {
          privateIPAddress: '10.0.0.5'
          privateIPAllocationMethod: 'Static'
          publicIPAddress: {
            id: publicIPAddress2.id
          }
          subnet: {
            id: subnetRef
          }
        }
      }
      {
        name: 'IPConfig-3'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: subnetRef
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
        sku: OSVersion
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nic.id
          properties: {
            primary: true
          }
        }
      ]
    }
  }
}

output hostname string = publicIPAddress.properties.dnsSettings.fqdn
