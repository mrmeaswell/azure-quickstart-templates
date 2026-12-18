@description('Virtual machine name.')
@minLength(1)
param vmName string

@description('Virtual machine size. Make sure VM size supports disk type.')
param vmSize string = 'Standard_D2s_v5'

@description('Ubuntu OS image version.')
@allowed([
  '22_04-lts-gen2'
])
param vmUbuntuOSVersion string = '22_04-lts-gen2'

@description('User name for the virtual machine.')
@minLength(1)
param vmAdminUsername string

@description('SSH rsa public key file as a string.')
param sshKeyData string

@description('Neo4J edition and version to install.')
@allowed([
  'neo4j'
  'neo4j-enterprise'
  'neo4j=3.2.1'
  'neo4j-enterprise=3.2.1'
  'neo4j=3.2.5'
  'neo4j-enterprise=3.2.5'
  'neo4j=3.3.0'
  'neo4j-enterprise=3.3.0'
])
param neo4jEdition string = 'neo4j'

@description('Unique DNS name for public IP Address. As in: publicIPAddressDns.location.cloudapp.azure.com')
@minLength(1)
param publicIPAddressDns string

@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

@description('Location for all resources.')
param location string = resourceGroup().location

var sshKeyPath = '/home/${vmAdminUsername}/.ssh/authorized_keys'
var scriptsFolder = 'scripts/'
var virtualNetworkName = '${vmName}-vnet'
var networkSecurityGroupName = '${vmName}-nsg'
var networkInterfaceName = '${vmName}-nic'
var publicIPAddressName = '${vmName}-ip'
var virtualNetworkPrefix = '10.0.0.0/16'
var virtualNetworkSubnetName = 'default'
var virtualNetworkSubnetPrefix = '10.0.0.0/24'
var networkInterfaceSubnetRef = resourceId(
  'Microsoft.Network/virtualNetworks/subnets',
  virtualNetworkName,
  virtualNetworkSubnetName
)

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: virtualNetworkName
  location: location
  tags: {
    displayName: virtualNetworkName
  }
  properties: {
    addressSpace: {
      addressPrefixes: [
        virtualNetworkPrefix
      ]
    }
    subnets: [
      {
        name: virtualNetworkSubnetName
        properties: {
          addressPrefix: virtualNetworkSubnetPrefix
          networkSecurityGroup: {
            id: networkSecurityGroup.id
          }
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
          description: 'Allow secure shell connections'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 1000
          direction: 'Inbound'
        }
      }
      {
        name: 'neo4j-allow-bolt'
        properties: {
          description: 'Allow Bolt protocol connections'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '7687'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 1010
          direction: 'Inbound'
        }
      }
      {
        name: 'neo4j-allow-http'
        properties: {
          description: 'Allow HTTP connections'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '7474'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 1020
          direction: 'Inbound'
        }
      }
      {
        name: 'neo4j-allow-https'
        properties: {
          description: 'Allow HTTPS connections'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '7473'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 1030
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource networkInterface 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: networkInterfaceName
  location: location
  tags: {
    displayName: networkInterfaceName
  }
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: networkInterfaceSubnetRef
          }
          publicIPAddress: {
            id: publicIPAddress.id
          }
        }
      }
    ]
  }
  dependsOn: [
    virtualNetwork
  ]
}

resource publicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName
  location: location
  tags: {
    displayName: publicIPAddressName
  }
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: publicIPAddressDns
    }
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  tags: {
    displayName: vmName
  }
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: vmName
      adminUsername: vmAdminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [
            {
              path: sshKeyPath
              keyData: sshKeyData
            }
          ]
        }
      }
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: vmUbuntuOSVersion
        version: 'latest'
      }
      osDisk: {
        name: '${vmName}_OSDisk'
        caching: 'ReadWrite'
        createOption: 'FromImage'
        managedDisk: {
          storageAccountType: 'Premium_LRS'
        }
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: networkInterface.id
        }
      ]
    }
  }
}

resource vmName_installneo4j 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'installneo4j'
  location: location
  tags: {
    displayName: 'installneo4j'
  }
  properties: {
    publisher: 'Microsoft.OSTCExtensions'
    type: 'CustomScriptForLinux'
    typeHandlerVersion: '1.4'
    autoUpgradeMinorVersion: true
    settings: {
      fileUris: [
        uri(_artifactsLocation, '${scriptsFolder}install-neo4j.sh${_artifactsLocationSasToken}')
      ]
    }
    protectedSettings: {
      commandToExecute: 'sh install-neo4j.sh ${neo4jEdition}'
    }
  }
}

output hostname string = publicIPAddress.properties.dnsSettings.fqdn
