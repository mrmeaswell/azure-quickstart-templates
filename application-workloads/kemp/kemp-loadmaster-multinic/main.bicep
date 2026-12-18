@description('Password for bal account')
@secure()
param balPassword string

@description('Username for bal account')
param balUsername string

@description('Name of the resource group that contains the existing virutal network.')
param existingvirtualNetworkResourceGroup string

@description('Name of the existing virutal network the KEMP LoadMaster will be deployed to.')
param existingvirtualNetworkName string

@description('Name of the existing subnet in the virtual network you want to use')
param existingsubnetName1 string

@description('Name of the existing subnet in the virtual network you want to use')
param existingsubnetName2 string

@description('Location for all resources.')
param location string = resourceGroup().location

@description('Size of the VM.')
param vmSize string = 'Standard_A2_V2'

var publicIPAddressType = 'Dynamic'
var vmName = 'VLM-MultiNIC'
var subnetRef1 = resourceId(
  existingvirtualNetworkResourceGroup,
  'Microsoft.Network/virtualNetworks/subnets',
  existingvirtualNetworkName,
  existingsubnetName1
)
var subnetRef2 = resourceId(
  existingvirtualNetworkResourceGroup,
  'Microsoft.Network/virtualNetworks/subnets',
  existingvirtualNetworkName,
  existingsubnetName2
)
var nicName1 = 'NIC1'
var nicName2 = 'NIC2'
var dnsNameForPublicIP = 'vlm${uniqueString(resourceGroup().id)}'
var imageOffer = 'vlm-azure'
var imagePublisher = 'kemptech'
var imageVersion = 'latest'
var imageSKU = 'basic-byol'
var publicIPAddressName = vmName

resource publicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName
  location: location
  tags: {
    displayName: 'PublicIPAddress'
  }
  properties: {
    publicIPAllocationMethod: publicIPAddressType
    dnsSettings: {
      domainNameLabel: dnsNameForPublicIP
    }
  }
}

resource nic1 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: nicName1
  location: location
  tags: {
    displayName: 'NetworkInterface'
  }
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: publicIPAddress.id
          }
          subnet: {
            id: subnetRef1
          }
        }
      }
    ]
  }
}

resource nic2 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: nicName2
  location: location
  tags: {
    displayName: 'NetworkInterface2'
  }
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: subnetRef2
          }
        }
      }
    ]
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  tags: {
    displayName: 'VirtualMachine'
  }
  plan: {
    name: imageSKU
    product: imageOffer
    publisher: imagePublisher
  }
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: vmName
      adminUsername: balUsername
      adminPassword: balPassword
    }
    storageProfile: {
      imageReference: {
        publisher: imagePublisher
        offer: imageOffer
        sku: imageSKU
        version: imageVersion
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
          id: nic1.id
          properties: {
            primary: true
          }
        }
        {
          id: nic2.id
          properties: {
            primary: false
          }
        }
      ]
    }
  }
}

output FQDN string = reference(publicIPAddress.id, '2019-11-01').dnsSettings.fqdn
