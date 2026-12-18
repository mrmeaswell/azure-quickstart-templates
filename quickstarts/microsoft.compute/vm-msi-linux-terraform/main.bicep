@description('Username for the Virtual Machine.')
param adminUsername string

@description('Authentication type')
@allowed([
  'password'
  'sshPublicKey'
])
param authenticationType string = 'sshPublicKey'

@description('Password for the Virtual Machine.')
@secure()
param adminPassword string = ''

@description('ssh key for the Virtual Machine.')
@secure()
param sshPublicKey string = ''

@description('The size of the VM to create')
param vmSize string = 'Standard_D2_V3'

@description('Installs Ubuntu Mate desktop GUI')
param desktopInstall bool = false

@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = 'https://raw.githubusercontent.com/Azure/azure-quickstart-templates/master/quickstarts/microsoft.compute/vm-msi-linux-terraform/'

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

@description('Location for all resources.')
param location string = resourceGroup().location

var dnsLabelPrefix = 'msi${uniqueString(resourceGroup().id)}'
var infraStorageAccountName = take('storeinfra${uniqueString(resourceGroup().id)}${dnsLabelPrefix}', 24)
var stateStorageAccountName = take('storestate${uniqueString(resourceGroup().id)}${dnsLabelPrefix}', 24)
var nicName = 'nic${vmName}'
var networkSecurityGroupName = 'nsg${vmName}'
var addressPrefix = '10.0.0.0/16'
var subnetName = 'Subnet'
var subnetPrefix = '10.0.0.0/24'
var publicIPAddressName = 'pip${uniqueString(resourceGroup().id)}'
var vmName = 'vm${uniqueString(resourceGroup().id)}'
var virtualNetworkName = 'vnet'
var subnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, subnetName)
var linuxConfiguration = {
  disablePasswordAuthentication: true
  ssh: {
    publicKeys: [
      {
        path: '/home/${adminUsername}/.ssh/authorized_keys'
        keyData: sshPublicKey
      }
    ]
  }
}
var contributor = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  '8e3af657-a8ff-443c-a75c-2fe8c4bcb635'
)
var installParm1 = ' -u ${adminUsername}'
var installParm2 = ' -s ${subscription().subscriptionId}'
var installParm3 = ' -a ${stateStorageAccountName}'
var installParm4 = ((desktopInstall == bool('true')) ? ' -d ${desktopInstall}' : '')
var installParm5 = ' -t ${subscription().tenantId}'

resource infraStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: infraStorageAccountName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'Storage'
  properties: {}
}

resource stateStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: stateStorageAccountName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'Storage'
  properties: {}
}

resource publicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: dnsLabelPrefix
    }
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
        name: subnetName
        properties: {
          addressPrefix: subnetPrefix
        }
      }
    ]
  }
}

resource networkSecurityGroup 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: networkSecurityGroupName
  location: location
  properties: {
    securityRules: [
      {
        name: 'default-allow-ssh'
        properties: {
          priority: 1000
          sourceAddressPrefix: '*'
          protocol: 'Tcp'
          destinationPortRange: '22'
          access: 'Allow'
          direction: 'Inbound'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'rdp-rule'
        properties: {
          description: 'Allow RDP'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 1001
          direction: 'Inbound'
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
            id: subnetRef
          }
        }
      }
    ]
    networkSecurityGroup: {
      id: networkSecurityGroup.id
    }
  }
  dependsOn: [
    virtualNetwork
  ]
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: vmName
      adminUsername: adminUsername
      adminPassword: adminPassword
      linuxConfiguration: ((authenticationType == 'password') ? json('null') : linuxConfiguration)
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: '22_04-lts-gen2'
        version: 'latest'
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
        storageUri: infraStorageAccount.properties.primaryEndpoints.blob
      }
    }
  }
}

resource id_contributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, contributor)
  properties: {
    roleDefinitionId: contributor
    principalId: reference(vmName, '2019-12-01', 'Full').identity.principalId
    scope: subscriptionResourceId('Microsoft.Resources/resourceGroups', resourceGroup().name)
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    vm
  ]
}

resource vmName_customscriptextension 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'customscriptextension'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.0'
    autoUpgradeMinorVersion: true
    settings: {
      fileUris: [
        uri(_artifactsLocation, 'scripts/infra.sh${_artifactsLocationSasToken}')
        uri(_artifactsLocation, 'scripts/install.sh${_artifactsLocationSasToken}')
        uri(_artifactsLocation, 'scripts/desktop.sh${_artifactsLocationSasToken}')
        uri(_artifactsLocation, 'scripts/azureProviderAndCreds.tf${_artifactsLocationSasToken}')
      ]
    }
    protectedSettings: {
      commandToExecute: 'bash infra.sh && bash install.sh ${installParm1}${installParm2}${installParm3}${installParm4}${installParm5} -k ${listKeys(stateStorageAccount.id,'2019-06-01').keys[0].value} -l ${reference(vmName,'2019-12-01','Full').identity.principalId}'
    }
  }
  dependsOn: [
    id_contributor
  ]
}

output fqdn string = reference(publicIPAddress.id, '2019-09-01').dnsSettings.fqdn
