@description('Location for all resources')
param location string = resourceGroup().location

@description('The username of the initial account to be created')
param adminUsername string

@description('The password of the initial account to be created')
@secure()
param adminPassword string

@description('The size of the datadisks to be striped. The total capacity will be this size multiplied by the number of data disks you specify.')
@allowed([
  32
  64
  128
  256
  512
  1024
  2048
  4095
])
param sizeOfEachDataDiskInGB int = 1024

@description('The number of data disks to include in the storage pool.')
@allowed([
  8
  16
  32
])
param numberOfDisks int = 32

@description('DNS name for the Public IP')
param dnsName string = 'vm-data-disks-${uniqueString(resourceGroup().id)}'

@description('VM Size, the list of sizes here all support premium and standard storage up to 32 data disks.')
@allowed([
  'Standard_D16s_v5'
  'Standard_D32s_v3'
  'Standard_D64s_v3'
])
param vmSize string = 'Standard_D16s_v5'

@description('Storage SKU type')
@allowed([
  'Premium_LRS'
  'StahdardSSD_LRS'
  'Standard_LRS'
])
param storageType string = 'Premium_LRS'

@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

var vmName = 'vm-high-iops'
var imagePublisher = 'MicrosoftWindowsServer'
var imageOffer = 'WindowsServer'
var imageSKU = '2022-Datacenter'
var virtualNetworkName = 'highIopsVNET'
var nicName = 'highIopsNIC'
var addressPrefix = '10.0.0.0/16'
var subnet1Name = 'Subnet-1'
var subnet1Prefix = '10.0.0.0/24'
var publicIPAddressName = 'highIopsPubIP'
var publicIPAddressType = 'Dynamic'
var configurationFunction = 'StoragePool.ps1\\StoragePool'
var modulesUrl = uri(_artifactsLocation, 'DSC/StoragePool.zip')
var DscExtensionName = 'DscExtension'
var subnet1Ref = resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, subnet1Name)
var networkSecurityGroupName = 'default-NSG'

resource publicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName
  location: location
  properties: {
    publicIPAllocationMethod: publicIPAddressType
    dnsSettings: {
      domainNameLabel: dnsName
    }
  }
}

resource networkSecurityGroup 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: networkSecurityGroupName
  location: location
  properties: {
    securityRules: [
      {
        name: 'default-allow-3389'
        properties: {
          priority: 1000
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
        name: subnet1Name
        properties: {
          addressPrefix: subnet1Prefix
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
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: publicIPAddress.id
          }
          subnet: {
            id: subnet1Ref
          }
        }
      }
    ]
  }
  dependsOn: [
    virtualNetwork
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
        caching: 'ReadWrite'
        createOption: 'FromImage'
        managedDisk: {
          storageAccountType: storageType
        }
      }
      dataDisks: [
        for j in range(0, numberOfDisks): {
          diskSizeGB: sizeOfEachDataDiskInGB
          lun: j
          name: '${vmName}_DataDisk${j}'
          createOption: 'Empty'
          managedDisk: {
            storageAccountType: storageType
          }
        }
      ]
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nic.id
        }
      ]
    }
  }
}

resource vmName_DscExtension 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: '${DscExtensionName}'
  location: location
  properties: {
    publisher: 'Microsoft.Powershell'
    type: 'DSC'
    typeHandlerVersion: '2.19'
    autoUpgradeMinorVersion: true
    settings: {
      ModulesUrl: modulesUrl
      SasToken: _artifactsLocationSasToken
      ConfigurationFunction: configurationFunction
      Properties: {
        MachineName: vmName
      }
    }
  }
}

output fqdn string = publicIPAddress.properties.dnsSettings.fqdn
