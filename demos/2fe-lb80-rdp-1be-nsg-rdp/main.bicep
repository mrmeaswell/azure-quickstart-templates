@description('Unique public DNS prefix for the deployment. The fqdn will look something like \'<dnsname>.westus.cloudapp.azure.com\'. Up to 62 chars, digits or dashes, lowercase, should start with a letter: must conform to \'^[a-z][a-z0-9-]{1,61}[a-z0-9]$\'.')
param publicDnsName string

@description('The name of the administrator of the new VM. Exclusion list: \'admin\',\'administrator\'')
param adminUsername string

@description('The password for the administrator account of the new VM')
@secure()
param adminPassword string

@description('Location for all resources.')
param location string = resourceGroup().location

@description('My New Image VM SKU')
param windowsVmSku string = '2022-Datacenter'

@description('SQL VM Image Offer')
param sqlVmOffer string = 'sql2019-ws2019'

@description('SQL VM Image SKU')
@allowed([
  'standard'
  'enterprise'
])
param sqlVmSku string = 'standard'

@description('SQL VM Size')
param sqlVmSize string = 'Standard_A1'

@description('Windows VM Size')
param windowsVmSize string = 'Standard_A1'

var vnetAddressRange = '10.0.0.0/16'
var subnetAddressRange = '10.0.0.0/24'
var subnetName = 'Subnet'
var vnetName = 'VNET'
var numberOfInstances = 2
var availabilitySetName = 'myavlset'
var vmName = 'vm'
var nicsql_var = '${vmName}sql'
var newStorageAccountName = 'st${uniqueString(resourceGroup().id)}'
var subnet_id = resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, subnetName)
var imagePublisher = 'MicrosoftWindowsServer'
var imageOffer = 'WindowsServer'
var SQLimagePublisher = 'MicrosoftSQLServer'
var networkSecurityGroupName = 'Subnet-nsg'

resource publicIp 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: 'publicIp'
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: publicDnsName
    }
  }
}

resource vmsqlIp 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: 'vmsqlIp'
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
  }
}

resource availabilitySet 'Microsoft.Compute/availabilitySets@2024-03-01' = {
  name: availabilitySetName
  location: location
  sku: {
    name: 'Aligned'
  }
  properties: {
    platformFaultDomainCount: 2
    platformUpdateDomainCount: 2
  }
}

resource newStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: newStorageAccountName
  location: location
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
}

resource networkSecurityGroup 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: networkSecurityGroupName
  location: location
  properties: {}
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressRange
      ]
    }
    subnets: [
      {
        name: 'Subnet'
        properties: {
          addressPrefix: subnetAddressRange
          networkSecurityGroup: {
            id: networkSecurityGroup.id
          }
        }
      }
    ]
  }
}

resource loadBalancer 'Microsoft.Network/loadBalancers@2024-01-01' = {
  name: 'loadBalancer'
  location: location
  properties: {
    frontendIPConfigurations: [
      {
        name: 'LBFE'
        properties: {
          publicIPAddress: {
            id: publicIp.id
          }
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'LBBAP'
      }
    ]
    inboundNatRules: [
      {
        name: 'rdp0'
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', 'loadBalancer', 'LBFE')
          }
          protocol: 'Tcp'
          frontendPort: 6001
          backendPort: 3389
          enableFloatingIP: false
        }
      }
      {
        name: 'rdp1'
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', 'loadBalancer', 'LBFE')
          }
          protocol: 'Tcp'
          frontendPort: 6002
          backendPort: 3389
          enableFloatingIP: false
        }
      }
    ]
    loadBalancingRules: [
      {
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/loadBalancers/frontendIpConfigurations', 'loadBalancer', 'LBFE')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', 'loadBalancer', 'LBBAP')
          }
          probe: {
            id: resourceId('Microsoft.Network/loadBalancers/probes', 'loadBalancer', 'lbprobe')
          }
          protocol: 'Tcp'
          frontendPort: 80
          backendPort: 80
          idleTimeoutInMinutes: 15
        }
        name: 'lbrule'
      }
    ]
    probes: [
      {
        properties: {
          protocol: 'Tcp'
          port: 80
          intervalInSeconds: 15
          numberOfProbes: 2
        }
        name: 'lbprobe'
      }
    ]
  }
}

resource vmsql 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: 'vmsql'
  location: location
  properties: {
    securityRules: [
      {
        name: 'default-allow-rdp'
        properties: {
          description: 'Allow RDP'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 1000
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource vm 'Microsoft.Network/networkInterfaces@2024-01-01' = [
  for i in range(0, numberOfInstances): {
    name: concat(vmName, i)
    location: location
    properties: {
      ipConfigurations: [
        {
          name: 'ipconfig'
          properties: {
            privateIPAllocationMethod: 'Dynamic'
            subnet: {
              id: subnet_id
            }
            loadBalancerBackendAddressPools: [
              {
                id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', 'loadBalancer', 'LBBAP')
              }
            ]
            loadBalancerInboundNatRules: [
              {
                id: resourceId('Microsoft.Network/loadBalancers/inboundNatRules', 'loadBalancer', 'rdp${i}')
              }
            ]
          }
        }
      ]
    }
    dependsOn: [
      vnet
      loadBalancer
    ]
  }
]

resource nicsql 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: nicsql_var
  location: location
  properties: {
    networkSecurityGroup: {
      id: vmsql.id
    }
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: vmsqlIp.id
          }
          subnet: {
            id: subnet_id
          }
        }
      }
    ]
  }
  dependsOn: [
    vnet
  ]
}

resource Microsoft_Compute_virtualMachines_vm 'Microsoft.Compute/virtualMachines@2024-03-01' = [
  for i in range(0, numberOfInstances): {
    name: concat(vmName, i)
    location: location
    properties: {
      availabilitySet: {
        id: availabilitySet.id
      }
      hardwareProfile: {
        vmSize: windowsVmSize
      }
      osProfile: {
        computerName: concat(vmName, i)
        adminUsername: adminUsername
        adminPassword: adminPassword
      }
      storageProfile: {
        imageReference: {
          publisher: imagePublisher
          offer: imageOffer
          sku: windowsVmSku
          version: 'latest'
        }
        osDisk: {
          createOption: 'FromImage'
        }
      }
      networkProfile: {
        networkInterfaces: [
          {
            id: resourceId('Microsoft.Network/networkInterfaces', concat(vmName, i))
          }
        ]
      }
      diagnosticsProfile: {
        bootDiagnostics: {
          enabled: true
          storageUri: newStorageAccount.properties.primaryEndpoints.blob
        }
      }
    }
    dependsOn: [
      newStorageAccount
      availabilitySet
    ]
  }
]

resource Microsoft_Compute_virtualMachines_vmsql 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vmsql'
  location: location
  properties: {
    hardwareProfile: {
      vmSize: sqlVmSize
    }
    osProfile: {
      computerName: '${vmName}sql'
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: {
        publisher: SQLimagePublisher
        offer: sqlVmOffer
        sku: sqlVmSku
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nicsql.id
        }
      ]
    }
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: true
        storageUri: newStorageAccount.properties.primaryEndpoints.blob
      }
    }
  }
}
