@description('Location for the resources.')
param location string = resourceGroup().location
param virtualMachineScaleSetName string

@allowed([
  'Confidential Disk Encryption with Platform managed key'
  'Confidential Disk Encryption with Customer managed key'
])
param useCustomerManagedKey string = 'Confidential Disk Encryption with Platform managed key'
param diskEncryptionSetId string = 'GEN-DES'
param storageAccountType string = 'Premium_LRS'
param adminUsername string

@secure()
param adminPassword string = newGuid()

@description('Type of authentication to use on the VMSS.')
@allowed([
  'password'
  'sshPublicKey'
])
param authenticationType string = 'sshPublicKey'

@description('Password or ssh key for the VMSS.')
@secure()
param adminPasswordOrKey string = newGuid()
param instanceCount int = 5

@allowed([
  'Windows'
  'Linux'
])
param osType string = 'Windows'
param vmSize string = 'Standard_DC2as_v5'

@description('Set this value for the windows os version')
@allowed([
  '2022-datacenter-smalldisk-g2'
  '2022-datacenter-g2'
  '2022-datacenter-core-smalldisk-g2'
  '2022-datacenter-core-g2'
  '2019-datacenter-smalldisk-g2'
  '2019-datacenter-gensecond'
  '2019-datacenter-core-smalldisk-g2'
  '2019-datacenter-core-g2'
])
param windowsCvmImage string = '2022-datacenter-smalldisk-g2'

@description('Set this value for the Linux os version')
@allowed([
  '20_04-lts-cvm'
  '22_04-lts-cvm'
  '9_3_cvm_sev_snp'
])
param linuxCvmImage string = '22_04-lts-cvm'

var networkSecurityGroupName = 'default-NSG'
var linuxVmImagePublisher = ((linuxCvmImage == '9_3_cvm_sev_snp') ? 'Redhat' : 'Canonical')
var linuxVmImageOffer = ((linuxCvmImage == '9_3_cvm_sev_snp')
  ? 'RHEL-CVM'
  : ((linuxCvmImage == '20_04-lts-cvm')
      ? '0001-COM-UBUNTU-CONFIDENTIAL-VM-FOCAL'
      : '0001-COM-UBUNTU-CONFIDENTIAL-VM-JAMMY'))
var vmImagePublisher = ((osType == 'Windows') ? 'MicrosoftWindowsServer' : linuxVmImagePublisher)
var vmImageOffer = ((osType == 'Windows') ? 'WindowsServer' : linuxVmImageOffer)
var vmImageSku = ((osType == 'Windows') ? windowsCvmImage : linuxCvmImage)
var computerNamePrefix = toLower(substring(concat(virtualMachineScaleSetName, uniqueString(resourceGroup().id)), 0, 9))
var addressPrefixes = [
  '10.4.0.0/16'
]
var subnets = [
  {
    name: 'default'
    properties: {
      addressPrefix: '10.4.0.0/20'
    }
  }
]
var virtualNetworkName = '${virtualMachineScaleSetName}-vnet'
var networkSecurityGroups = [
  {
    name: networkSecurityGroupName
  }
]
var linuxSecurityRules = [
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
var windowsSecurityRules = [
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
var networkInterfaceConfigurations = [
  {
    name: '${virtualMachineScaleSetName}-nic01'
    primary: true
    subnetId: '${virtualNetwork.id}/subnets/default'
    enableAcceleratedNetworking: false
    nsgId: resourceId('Microsoft.Network/networkSecurityGroups', networkSecurityGroups[0].name)
  }
]
var linuxKeyConfiguration = {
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
var linuxOsProfile = {
  computerNamePrefix: computerNamePrefix
  adminUsername: adminUsername
  adminPassword: adminPasswordOrKey
  linuxConfiguration: ((authenticationType == 'password') ? json('null') : linuxKeyConfiguration)
}
var windowsOsProfile = {
  computerNamePrefix: computerNamePrefix
  adminUsername: adminUsername
  adminPassword: adminPassword
}
var diskEncryptionSetId_var = {
  id: diskEncryptionSetId
}
var diskEncryptionSet = ((useCustomerManagedKey == 'Confidential Disk Encryption with Platform managed key')
  ? json('null')
  : diskEncryptionSetId_var)

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  location: location
  name: virtualNetworkName
  properties: {
    addressSpace: {
      addressPrefixes: addressPrefixes
    }
    subnets: subnets
  }
}

resource networkSecurityGroup 'Microsoft.Network/networkSecurityGroups@2024-01-01' = [
  for i in range(0, length(networkSecurityGroups)): {
    location: location
    name: networkSecurityGroupName
    properties: {
      securityRules: ((osType == 'Linux') ? linuxSecurityRules : windowsSecurityRules)
    }
  }
]

resource virtualMachineScaleSet 'Microsoft.Compute/virtualMachineScaleSets@2024-03-01' = {
  location: location
  name: virtualMachineScaleSetName
  sku: {
    name: vmSize
    capacity: int(instanceCount)
  }
  properties: {
    virtualMachineProfile: {
      storageProfile: {
        osDisk: {
          createOption: 'fromImage'
          managedDisk: {
            storageAccountType: storageAccountType
            securityProfile: {
              securityEncryptionType: 'DiskWithVMGuestState'
              diskEncryptionSet: diskEncryptionSet
            }
          }
        }
        imageReference: {
          publisher: vmImagePublisher
          offer: vmImageOffer
          sku: vmImageSku
          version: 'latest'
        }
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          for item in networkInterfaceConfigurations: {
            name: item.name
            properties: {
              primary: item.primary
              enableAcceleratedNetworking: item.enableAcceleratedNetworking
              ipConfigurations: [
                {
                  name: '${take(item.name,(80-length('-defaultIpConfiguration')))}-defaultIpConfiguration'
                  properties: {
                    subnet: {
                      id: item.subnetId
                    }
                    primary: item.primary
                  }
                }
              ]
              networkSecurityGroup: ((item.nsgId == '') ? json('null') : json('{"id": "${item.nsgId}"}'))
            }
          }
        ]
      }
      osProfile: ((osType == 'Linux') ? linuxOsProfile : windowsOsProfile)
      securityProfile: {
        securityType: 'ConfidentialVM'
        uefiSettings: {
          secureBootEnabled: true
          vTpmEnabled: true
        }
      }
    }
    singlePlacementGroup: false
    upgradePolicy: {
      mode: 'Manual'
    }
    orchestrationMode: 'Uniform'
    platformFaultDomainCount: 1
  }
  dependsOn: [
    networkSecurityGroup
  ]
}

output adminUsername string = adminUsername
