@description('Name for the Virtual Machine.')
param virtualMachineName string

@description('Username for the Virtual Machine.')
param adminUsername string

@description('The Git Url of the app')
param appGitLocation string = 'https://github.com/evillgenius75/gbb-todo'

@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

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

@description('Default VM Size')
param vmSize string = 'Standard_F1'

var nicName = 'nicCard'
var publicIPAddressName = 'publicIP'
var publicIPAddressType = 'Dynamic'
var nsgName = 'nsg'
var virtualNetworkName = 'vnet'
var newStorageAccountName = 'storage${uniqueString(resourceGroup().id)}'
var dnsNameForPublicIP = 'pip${uniqueString(resourceGroup().id)}'
var customExtensionScriptFileName = 'mongo_nodejs.sh'
var todoAppTags = {
  provider: 'NA'
}
var quickstartTags = {
  name: 'todoApp'
}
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

resource newStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: newStorageAccountName
  location: location
  tags: {
    displayName: 'Storage Account'
    quickstartName: quickstartTags.name
    provider: todoAppTags.provider
  }
  kind: 'Storage'
  sku: {
    name: 'Standard_LRS'
  }
}

resource publicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName
  location: location
  tags: {
    displayName: 'Public IP'
    quickstartName: quickstartTags.name
    provider: todoAppTags.provider
  }
  properties: {
    publicIPAllocationMethod: publicIPAddressType
    dnsSettings: {
      domainNameLabel: dnsNameForPublicIP
    }
  }
}

resource nsg 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: nsgName
  location: location
  tags: {
    displayName: 'Network Security Group'
    quickstartName: quickstartTags.name
    provider: todoAppTags.provider
  }
  properties: {
    securityRules: [
      {
        name: 'SSH-allow'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '10.0.0.0/16'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
      {
        name: 'Nodejs-allow'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '8080'
          destinationAddressPrefix: '10.0.0.0/16'
          sourceAddressPrefix: 'Internet'
          access: 'Allow'
          priority: 120
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: virtualNetworkName
  location: location
  tags: {
    displayName: 'Virtual Network'
    quickstartName: quickstartTags.name
    provider: todoAppTags.provider
  }
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'subnet'
        properties: {
          addressPrefix: '10.0.0.0/24'
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
    ]
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: nicName
  location: location
  tags: {
    displayName: 'Network Interface Card'
    quickstartName: quickstartTags.name
    provider: todoAppTags.provider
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
            id: resourceId('Microsoft.Network/virtualNetworks/subnets/', virtualNetworkName, 'subnet')
          }
        }
      }
    ]
  }
  dependsOn: [
    virtualNetwork
  ]
}

resource virtualMachine 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: virtualMachineName
  location: location
  tags: {
    displayName: 'Virtual Machine'
    quickstartName: quickstartTags.name
    provider: todoAppTags.provider
  }
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: virtualMachineName
      adminUsername: adminUsername
      adminPassword: adminPasswordOrKey
      linuxConfiguration: ((authenticationType == 'password') ? json('null') : linuxConfiguration)
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: '22_04-lts-gen2'
        version: 'latest'
      }
      osDisk: {
        name: '${virtualMachineName}_OSDisk'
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

resource virtualMachineName_customExtension 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: virtualMachine
  name: 'customExtension'
  location: location
  tags: {
    displayName: 'customExtension'
  }
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.0'
    autoUpgradeMinorVersion: true
    settings: {
      fileUris: [
        uri(_artifactsLocation, 'scripts/${customExtensionScriptFileName}${_artifactsLocationSasToken}')
      ]
      commandToExecute: 'sh ${customExtensionScriptFileName} ${appGitLocation}'
    }
  }
}

output adminUsername string = adminUsername
output publicIP string = publicIPAddress.properties.dnsSettings.fqdn
