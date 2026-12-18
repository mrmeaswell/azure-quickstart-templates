@description('The administrative user on the Windows VM.')
@minLength(1)
param vmAdminUserName string

@description('The administrative user password.')
@secure()
param vmAdminPassword string

@description('The name of the virtual network resource')
@minLength(1)
param vNetName string = 'demo-vnet'

@description('The DNS prefix assigned to the public IP address resource.')
@minLength(1)
param vmPIPDnsName string

@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

@description('Location for all resources.')
param location string = resourceGroup().location

@description('VM Size')
@allowed([
  'Standard_D2s_v5'
])
param vmSize string = 'Standard_D2s_v5'

var vNetPrefix = '10.0.0.0/16'
var vNetSubnet1Name = 'subnet-01'
var vNetSubnet1Prefix = '10.0.0.0/24'
var storageAccountType = [
  'Premium_LRS'
  'Standard_LRS'
]
var storageAccountNamePrefix = [
  'premium'
  'standard'
]
var vmImagePublisher = 'MicrosoftWindowsServer'
var vm1ImageOffer = 'WindowsServer'
var vmName = 'demo-01'
var vmWindowsOSVersion = '2022-Datacenter'
var vmNicName = '${vmName}-nic-0'
var vmPIPName = '${vmName}-PIP'
var networkSecurityGroupName = 'default-NSG'
var dscConfigureVM = {
  scriptFileUri: uri(_artifactsLocation, 'dsc/vmDemo.zip${_artifactsLocationSasToken}')
  script: 'vmDemo.ps1'
  function: 'vmDemo'
}

resource storageAccountNamePrefix_id 'Microsoft.Storage/storageAccounts@2023-05-01' = [
  for (item, i) in storageAccountType: {
    name: concat(storageAccountNamePrefix[i], uniqueString(resourceGroup().id))
    location: location
    tags: {
      displayName: concat(storageAccountNamePrefix[i], uniqueString(resourceGroup().id))
    }
    sku: {
      name: item
    }
  }
]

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

resource vNet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: vNetName
  location: location
  tags: {
    displayName: vNetName
  }
  properties: {
    addressSpace: {
      addressPrefixes: [
        vNetPrefix
      ]
    }
    subnets: [
      {
        name: vNetSubnet1Name
        properties: {
          addressPrefix: vNetSubnet1Prefix
          networkSecurityGroup: {
            id: networkSecurityGroup.id
          }
        }
      }
    ]
  }
}

resource vmNic 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: vmNicName
  location: location
  tags: {
    displayName: vmNicName
  }
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: resourceId('Microsoft.Network/virtualNetworks/subnets/', vNetName, vNetSubnet1Name)
          }
          publicIPAddress: {
            id: vmPIP.id
          }
        }
      }
    ]
  }
  dependsOn: [
    vNet
  ]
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
      adminUsername: vmAdminUserName
      adminPassword: vmAdminPassword
    }
    storageProfile: {
      imageReference: {
        publisher: vmImagePublisher
        offer: vm1ImageOffer
        sku: vmWindowsOSVersion
        version: 'latest'
      }
      osDisk: {
        name: '${vmName}_OSDisk'
        caching: 'ReadWrite'
        createOption: 'FromImage'
      }
      dataDisks: [
        {
          name: '${vmName}_DataDisk1'
          lun: 0
          diskSizeGB: 100
          caching: 'None'
          createOption: 'Empty'
        }
        {
          name: '${vmName}_DataDisk2'
          lun: 1
          diskSizeGB: 100
          caching: 'ReadOnly'
          createOption: 'Empty'
        }
        {
          name: '${vmName}_DataDisk3'
          lun: 2
          diskSizeGB: 100
          caching: 'ReadWrite'
          createOption: 'Empty'
        }
        {
          name: '${vmName}_DataDisk4'
          lun: 3
          diskSizeGB: 1023
          caching: 'None'
          createOption: 'Empty'
        }
      ]
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: vmNic.id
        }
      ]
    }
  }
  dependsOn: [
    storageAccountNamePrefix_id
  ]
}

resource vmName_DSC 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'DSC'
  location: location
  tags: {
    displayName: '${vmName}/DSC'
  }
  properties: {
    publisher: 'Microsoft.Powershell'
    type: 'DSC'
    typeHandlerVersion: '2.9'
    autoUpgradeMinorVersion: true
    settings: {
      configuration: {
        configuration: {
          url: dscConfigureVM.scriptFileUri
          script: dscConfigureVM.script
          function: dscConfigureVM.function
        }
        configurationArguments: {
          nodeName: vmName
        }
      }
    }
  }
}

resource vmPIP 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: vmPIPName
  location: location
  tags: {
    displayName: vmPIPName
  }
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: vmPIPDnsName
    }
  }
}

output vmURI string = vmPIP.properties.dnsSettings.fqdn
