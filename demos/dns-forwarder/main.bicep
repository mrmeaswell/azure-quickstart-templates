@description('Name of the Virtual Machine.')
param vmName string = 'dnsproxy'

@description('User name for the Virtual Machine.')
param adminUsername string

@description('The name of the storage account for diagnostics.  Storage account names must be globally unique.')
param storageAccountName string

@description('This is the IP address to forward DNS queries to. The default value represents Azure\'s internal DNS recursive resolvers.')
param forwardIP string = '168.63.129.16'

@description('Location for all resources.')
param location string = resourceGroup().location

@description('Type of authentication to use on the Virtual Machine. SSH key is recommended.')
@allowed([
  'sshPublicKey'
  'password'
])
param authenticationType string = 'sshPublicKey'

@description('SSH Key or password for the Virtual Machine. SSH key is recommended.')
@secure()
param adminPasswordOrKey string

@description('Virtual machine size')
param vmSize string = 'Standard_D2s_v5'

@description('The base URI where artifacts required by this template are located.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

var ubuntuOSVersion = '22_04-lts-gen2'
var asetName = 'dnsproxy-avail'
var nsgName = 'dnsproxy-nsg'
var vnetName = 'dnsproxy-vnet'
var vnetAddressPrefix = '10.0.0.0/8'
var subNet1Name = 'subnet1'
var subNet1Prefix = '10.1.0.0/16'
var storType = 'Standard_LRS'
var location_var = location
var nicName = '${vmName}-nic'
var pipName = '${vmName}-pip'
var scriptUrl = uri(_artifactsLocation, 'forwarderSetup.sh${_artifactsLocationSasToken}')
var linuxConfiguration = {
  disablePasswordAuthentication: true
  ssh: {
    publicKeys: [
      {
        path: '/home/${adminUsername}/.ssh/authorized_keys'
        keyData: adminPasswordOrKey
      }
    ]
  }
}

resource storageAccount 'Microsoft.Storage/StorageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location_var
  sku: {
    name: storType
  }
  kind: 'StorageV2'
}

resource aset 'Microsoft.Compute/availabilitySets@2024-03-01' = {
  name: asetName
  location: location_var
  sku: {
    name: 'Aligned'
  }
  properties: {
    platformFaultDomainCount: 2
    platformUpdateDomainCount: 2
  }
}

resource nsg 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: nsgName
  location: location_var
  properties: {
    securityRules: [
      {
        name: 'allow_ssh_in'
        properties: {
          description: 'The only thing allowed is SSH'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: vnetName
  location: location_var
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressPrefix
      ]
    }
    subnets: [
      {
        name: subNet1Name
        properties: {
          addressPrefix: subNet1Prefix
        }
      }
    ]
  }
}

resource pip 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: pipName
  location: location_var
  properties: {
    publicIPAllocationMethod: 'Dynamic'
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: nicName
  location: location_var
  properties: {
    networkSecurityGroup: {
      id: nsg.id
    }
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: pip.id
          }
          subnet: {
            id: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, subNet1Name)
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
  location: location_var
  properties: {
    availabilitySet: {
      id: aset.id
    }
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: vmName
      adminUsername: adminUsername
      adminPassword: adminPasswordOrKey
      linuxConfiguration: ((authenticationType == 'password') ? json('null') : linuxConfiguration)
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: ubuntuOSVersion
        version: 'latest'
      }
      osDisk: {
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
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: true
        storageUri: reference(resourceId('Microsoft.Storage/storageAccounts', toLower(storageAccountName))).primaryEndpoints.blob
      }
    }
  }
  dependsOn: [
    storageAccount
  ]
}

resource vmName_setupdnsfirewall 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'setupdnsfirewall'
  location: location_var
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.0'
    autoUpgradeMinorVersion: true
    settings: {
      fileUris: [
        scriptUrl
      ]
      commandToExecute: 'sh forwarderSetup.sh ${forwardIP} ${vnetAddressPrefix}'
    }
  }
}
