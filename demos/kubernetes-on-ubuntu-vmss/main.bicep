@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

@description('The name of your VM master node.')
param vmName string

@description('The name of your VMSS cluster.')
param vmssName string

@description('Location for all resources.')
param location string = resourceGroup().location

@description('Username for the Virtual Machine.')
param adminUsername string

@description('SSH Key for the Virtual Machine.')
@secure()
param adminKey string

@description('The initial node size of your VMSS cluster.')
param defaultNodeCount int = 1

@description('The min node size of your VMSS cluster.')
param minNodeCount int = 1

@description('The max node size of your VMSS cluster.')
param maxNodeCount int = 20

@description('ServicePrincipal ClientID')
param spClientId string

@description('ServicePrincipal Secret')
@secure()
param spClientSecret string

@description('Unique DNS Name for the Public IP used to access the Virtual Machine.')
param dnsLabelPrefix string = toLower('k8s-cluster-${uniqueString(resourceGroup().id)}')

@description('Unique DNS Name for the Public IP used to access the VMSS.')
param vmssDnsLabelPrefix string = toLower('k8s-vmss-cluster-${uniqueString(resourceGroup().id)}')

@description('The size of the VM')
param vmSize string = 'Standard_D2s_v5'

@description('Name of the VNET')
param virtualNetworkName string = 'vNet'

@description('Name of the subnet in the virtual network')
param subnetName string = 'Subnet'

@description('Name of the VMSS subnet in the virtual network')
param vmssSubnetName string = 'VMSSSubnet'

var publicIpAddressName = '${vmName}PublicIP'
var vmssPublicIpAddressName = '${vmssName}PublicIP'
var networkInterfaceName = '${vmName}NetInt'
var subnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, subnetName)
var vmssSubnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, vmssSubnetName)
var osDiskType = 'StandardSSD_LRS'
var scriptsDir = 'scripts'
var masterScriptFileName = 'cloud-init-master.sh'
var vmssScriptFileName = 'cloud-init-vmss.sh'
var subscriptionId = subscription().subscriptionId
var tenantId = subscription().tenantId

resource networkInterface 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: networkInterfaceName
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: {
            id: subnetRef
          }
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: publicIpAddress.id
          }
        }
      }
    ]
  }
  dependsOn: [
    virtualNetwork
  ]
}

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: virtualNetworkName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: vmssSubnetName
        properties: {
          addressPrefix: '10.0.0.0/24'
        }
      }
      {
        name: subnetName
        properties: {
          addressPrefix: '10.0.1.0/24'
        }
      }
    ]
  }
}

resource publicIpAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIpAddressName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    publicIPAddressVersion: 'IPv4'
    dnsSettings: {
      domainNameLabel: dnsLabelPrefix
    }
    idleTimeoutInMinutes: 10
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    storageProfile: {
      osDisk: {
        createOption: 'FromImage'
        managedDisk: {
          storageAccountType: osDiskType
        }
      }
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
          id: networkInterface.id
        }
      ]
    }
    osProfile: {
      computerName: vmName
      adminUsername: adminUsername
      adminPassword: adminKey
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [
            {
              path: '/home/${adminUsername}/.ssh/authorized_keys'
              keyData: adminKey
            }
          ]
        }
      }
    }
  }
}

resource vmName_customScript 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'customScript'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.0'
    autoUpgradeMinorVersion: true
    protectedSettings: {
      commandToExecute: 'bash ${masterScriptFileName} ${spClientId} ${spClientSecret} ${resourceGroup().name} ${subscriptionId} ${tenantId}'
      fileUris: [
        uri(_artifactsLocation, '${scriptsDir}/${masterScriptFileName}${_artifactsLocationSasToken}')
      ]
    }
  }
}

resource vmss 'Microsoft.Compute/virtualMachineScaleSets@2024-03-01' = {
  name: vmssName
  tags: {
    'cluster-autoscaler-enabled': 'true'
    'cluster-autoscaler-name': resourceGroup().name
    min: minNodeCount
    max: maxNodeCount
    poolName: vmssName
  }
  location: location
  sku: {
    name: vmSize
    tier: 'Standard'
    capacity: defaultNodeCount
  }
  properties: {
    overprovision: false
    upgradePolicy: {
      mode: 'Manual'
    }
    virtualMachineProfile: {
      storageProfile: {
        osDisk: {
          createOption: 'FromImage'
          caching: 'ReadWrite'
        }
        imageReference: {
          publisher: 'Canonical'
          offer: '0001-com-ubuntu-server-jammy'
          sku: '22_04-lts-gen2'
          version: 'latest'
        }
      }
      osProfile: {
        computerNamePrefix: vmssName
        adminUsername: adminUsername
        adminPassword: adminKey
        linuxConfiguration: {
          disablePasswordAuthentication: true
          ssh: {
            publicKeys: [
              {
                path: '/home/${adminUsername}/.ssh/authorized_keys'
                keyData: adminKey
              }
            ]
          }
        }
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          {
            name: 'nic${vmssName}'
            properties: {
              primary: true
              ipConfigurations: [
                {
                  name: 'ipconfigVmss${vmssName}'
                  properties: {
                    subnet: {
                      id: vmssSubnetRef
                    }
                    publicIPAddressConfiguration: {
                      name: vmssPublicIpAddressName
                      properties: {
                        idleTimeoutInMinutes: 10
                        dnsSettings: {
                          domainNameLabel: vmssDnsLabelPrefix
                        }
                      }
                    }
                  }
                }
              ]
            }
          }
        ]
      }
      extensionProfile: {
        extensions: [
          {
            name: 'customVmssScript'
            properties: {
              publisher: 'Microsoft.Azure.Extensions'
              type: 'CustomScript'
              typeHandlerVersion: '2.0'
              autoUpgradeMinorVersion: true
              protectedSettings: {
                commandToExecute: 'bash ${vmssScriptFileName} ${spClientId} ${spClientSecret} ${resourceGroup().name} ${subscriptionId} ${tenantId} ${location} ${vmssSubnetName} ${virtualNetworkName}'
                fileUris: [
                  uri(_artifactsLocation, '${scriptsDir}/${vmssScriptFileName}${_artifactsLocationSasToken}')
                ]
              }
            }
          }
        ]
      }
    }
  }
  dependsOn: [
    networkInterface
  ]
}

output adminUsername string = adminUsername
output hostname string = publicIpAddress.properties.dnsSettings.fqdn
output sshCommand string = 'ssh ${adminUsername}@${publicIpAddress.properties.dnsSettings.fqdn}'
