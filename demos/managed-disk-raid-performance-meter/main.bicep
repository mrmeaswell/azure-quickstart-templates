@description('Size of the VM that runs the test.')
@allowed([
  'Standard_A5'
  'Standard_A8'
  'Standard_D8_v3'
  'Standard_D16_v3'
  'Standard_D8s_v5'
  'Standard_D16s_v5'
  'Standard_D4_v3'
  'Standard_D32_v3'
  'Standard_D4s_v5'
  'Standard_D32s_v3'
])
param vmSize string = 'Standard_D4_v3'

@description('Data disk caching type for the test disk.')
@allowed([
  ''
  'ReadOnly'
  'ReadWrite'
])
param dataDiskHostCaching string = 'ReadOnly'

@description('Disk size in GB.')
@allowed([
  '128'
  '512'
  '1023'
])
param diskSizeGB string = '1023'

@description('Number of disks striped in RAID. Should not be greater than selected instance type allows.')
@minValue(1)
@maxValue(10)
param disksInRAID int = 5

@description('Disk test type to run. (rand: random, sequential otherwise; rw - read/write).')
@allowed([
  'read'
  'write'
  'randread'
  'randwrite'
  'randtrim'
  'rw'
  'readwrite'
  'randrw'
])
param testType string = 'write'

@description('Size of the file to test.')
@allowed([
  '32m'
  '64m'
  '128m'
  '256m'
  '512m'
  '1g'
  '2g'
  '10g'
  '30g'
])
param testSize string = '1g'

@description('Size of the block to test.')
@allowed([
  '4k'
  '8k'
  '16k'
  '32k'
  '64k'
  '128k'
  '256k'
])
param testBlockSize string = '64k'

@description('Number of seconds for the test to run.')
param secondsToRunTest int = 30

@description('Number of worker threads for the test to run.')
@minValue(1)
@maxValue(10)
param threadsToRunTest int = 8

@description('Username for the test VMs.')
param adminUsername string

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

var osVersion = '22_04-lts-gen2'
var imagePublisher = 'Canonical'
var imageOffer = '0001-com-ubuntu-server-jammy'
var nicName = 'testVMNic'
var addressPrefix = '10.0.0.0/16'
var subnetName = 'Subnet'
var subnetPrefix = '10.0.0.0/24'
var storageAccountType = 'Standard_LRS'
var publicIPAddressName = 'publicIP'
var virtualNetworkName = 'testVNET'
var scriptFolder = 'scripts'
var storageAccountName = '${uniqueString(resourceGroup().id)}storage'
var frontEndNSGName = 'webtestnsg-${uniqueString(resourceGroup().id)}'
var vmName = 'testVM'
var testScriptFileName = 'disktest.sh'
var diskArray = [
  {
    diskSizeGB: diskSizeGB
    lun: 0
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
  {
    diskSizeGB: diskSizeGB
    lun: 1
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
  {
    diskSizeGB: diskSizeGB
    lun: 2
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
  {
    diskSizeGB: diskSizeGB
    lun: 3
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
  {
    diskSizeGB: diskSizeGB
    lun: 4
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
  {
    diskSizeGB: diskSizeGB
    lun: 5
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
  {
    diskSizeGB: diskSizeGB
    lun: 6
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
  {
    diskSizeGB: diskSizeGB
    lun: 7
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
  {
    diskSizeGB: diskSizeGB
    lun: 8
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
  {
    diskSizeGB: diskSizeGB
    lun: 9
    caching: dataDiskHostCaching
    createOption: 'Empty'
  }
]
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

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: storageAccountType
  }
  kind: 'Storage'
}

resource publicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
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
            id: resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, subnetName)
          }
        }
      }
    ]
  }
  dependsOn: [
    virtualNetwork
  ]
}

resource frontEndNSG 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: frontEndNSGName
  location: location
  tags: {
    displayName: 'NSG'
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
    ]
  }
  dependsOn: [
    publicIPAddress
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
      adminPassword: adminPasswordOrKey
      linuxConfiguration: ((authenticationType == 'password') ? json('null') : linuxConfiguration)
    }
    storageProfile: {
      imageReference: {
        publisher: imagePublisher
        offer: imageOffer
        sku: osVersion
        version: 'latest'
      }
      osDisk: {
        caching: 'ReadWrite'
        createOption: 'FromImage'
      }
      dataDisks: take(diskArray, disksInRAID)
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
        storageUri: concat(reference(storageAccountName, '2021-01-01').primaryEndpoints.blob)
      }
    }
  }
  dependsOn: [
    storageAccount
  ]
}

resource vmName_CustomScriptExtension 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'CustomScriptExtension'
  location: location
  properties: {
    publisher: 'Microsoft.OSTCExtensions'
    type: 'CustomScriptForLinux'
    typeHandlerVersion: '1.5'
    autoUpgradeMinorVersion: true
    settings: {
      fileUris: [
        uri(_artifactsLocation, '${scriptFolder}/${testScriptFileName}${_artifactsLocationSasToken}')
      ]
      commandToExecute: 'sudo bash ${testScriptFileName} ${testSize} ${testType} ${secondsToRunTest} ${threadsToRunTest} ${testBlockSize} ${disksInRAID}'
    }
  }
}

output testresult string = trim(split(vmName_CustomScriptExtension.properties.instanceView.statuses[0].message, '\n')[2])
