@description('User name for the Web Server VM.')
@minLength(1)
param adminUsername string

@description('Globally unique DNS Name for the Public IP used to access the Web Server VM.')
@minLength(1)
param dnsNameForPublicIP string

@description('The Ubuntu version for the Web Server VM. Allowed values: 14.04.5-LTS, 16.04.0-LTS')
param ubuntuOSVersion string = '22_04-lts-gen2'

@description('Test page you want to create on the Web Server.')
param testPage string = 'index.html'

@description('Test page title.')
param testPageTitle string = 'Test Page'

@description('Test page content body markup.')
param testPageBody string = '<p>This is a test page.</p>'

@description('Set to True to install PHP.')
param installPHP bool = false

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

@description('VM Size.')
param vmSize string = 'Standard_D2s_v5'

var imagePublisher = 'Canonical'
var imageOffer = '0001-com-ubuntu-server-jammy'
var nicName = 'webtestnic-${dnsNameForPublicIP}-${uniqueString(resourceGroup().id)}'
var addressPrefix = '10.0.0.0/16'
var subnetName = 'Subnet'
var subnetPrefix = '10.0.0.0/24'
var vhdStorageType = 'Standard_LRS'
var publicIPAddressType = 'Dynamic'
var vmName = 'webtestvm-${dnsNameForPublicIP}-${uniqueString(resourceGroup().id)}'
var virtualNetworkName = 'webtestvnet-${uniqueString(resourceGroup().id,dnsNameForPublicIP)}'
var subnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, subnetName)
var vhdStorageName = 'webtestvhd${uniqueString(resourceGroup().id,dnsNameForPublicIP)}'
var singleQuote = '\''
var frontEndNSGName = 'webtestnsg-${uniqueString(resourceGroup().id,dnsNameForPublicIP)}'
var testPageMarkup = '<html><head><title>${testPageTitle}</title></head><body>${testPageBody}</body></html>'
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

resource vhdStorage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: vhdStorageName
  location: location
  tags: {
    displayName: 'StorageAccount'
  }
  sku: {
    name: vhdStorageType
  }
}

resource dnsNameForPublicIP_resource 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: dnsNameForPublicIP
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

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: virtualNetworkName
  location: location
  tags: {
    displayName: 'VirtualNetwork'
  }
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

resource frontEndNSG 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: frontEndNSGName
  location: location
  tags: {
    displayName: 'NSG - Web Server'
  }
  properties: {
    securityRules: [
      {
        name: 'ssh-rule'
        properties: {
          description: 'Allow SSH'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'web-rule'
        properties: {
          description: 'Allow Web'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 101
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: nicName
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
            id: dnsNameForPublicIP_resource.id
          }
          subnet: {
            id: subnetRef
          }
        }
      }
    ]
    networkSecurityGroup: {
      id: frontEndNSG.id
    }
  }
  dependsOn: [
    virtualNetwork
  ]
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  tags: {
    displayName: 'VirtualMachine'
  }
  properties: {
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
        publisher: imagePublisher
        offer: imageOffer
        sku: ubuntuOSVersion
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
    vhdStorage
  ]
}

resource vmName_PrepareServer 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'PrepareServer'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.0'
    settings: {
      fileUris: [
        uri(_artifactsLocation, 'scripts/prepwebserver.sh${_artifactsLocationSasToken}')
      ]
      commandToExecute: 'sh prepwebserver.sh ${string(installPHP)} ${singleQuote}${testPageMarkup}${singleQuote} ${testPage} ${singleQuote}${ubuntuOSVersion}${singleQuote}'
    }
  }
}

output fqdn string = dnsNameForPublicIP_resource.properties.dnsSettings.fqdn
output pageContent string = testPageMarkup
