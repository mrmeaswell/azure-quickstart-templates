@description('azure region where is deployed the vnet1')
param location string = resourceGroup().location

@description('VM Admin username')
param adminUsername string

@description('VM Admin password')
@secure()
param adminPassword string

@description('Virtual Network name')
param vnetName string = 'vnet1'

@description('Virtual Network address space')
param addressSpace1Prefix string = '10.1.0.0/16'

@description('subnet for hosting the Route Server. RouteServerSubnet is fixed name and it can\'t be changed.')
param subnet1Name string = 'RouteServerSubnet'

@description('address prefix assigned to the subnet1')
param subnet1Prefix string = '10.1.1.0/24'

@description('name of the subnet2')
param subnet2Name string = 'subnet2'

@description('address prefix assigned to the subnet2')
param subnet2Prefix string = '10.1.2.0/24'

@description('name of the subnet3')
param subnet3Name string = 'subnet3'

@description('address prefix assigned to the subnet3')
param subnet3Prefix string = '10.1.3.0/24'

@description('name of the subnet4')
param subnet4Name string = 'subnet4'

@description('address prefix assigned to the subnet4')
param subnet4Prefix string = '10.1.4.0/24'

@description('address prefix assigned to the GatewaySubnet')
param gatewaysubnetPrefix string = '10.1.5.0/24'

@description('Route Server name')
param routeServerName string = 'routesrv1'

@description('private IP address of the VM running Quagga. it is the BGP remote peer of Route Server. The value is referenced in the quaggadeploy.sh script')
param peering1IP string = '10.1.4.10'

@description('ASN assigned to Quagga. The value is referenced in the script quaggadeploy.sh')
param peering1ASN int = 65001

@description('Route Server BGP connection name to establish the peer with Quagga')
param rsBGPconnectionName string = 'bgp-conn1'

@description('Route Server configuration name')
param vHubIPconfigName string = 'ipconfig1'

@description('Virtual Machine name')
param vmName string = 'vm1'

@description('private IP of the VM. This IP has to match with the IP specified in the quaggadeploy.sh bash script')
param vmPrivIP string = '10.1.4.10'

@description('VM Size')
param vmSize string = 'Standard_B2s'

@description('name of the network security group applied to the subnets')
param nsgName string = 'nsg1'

@description('The base URI where artifacts required by this template are located. For example, if stored on a public GitHub repo, you\'d use the following URI: https://raw.githubusercontent.com/Azure/azure-quickstart-templates/master/quickstarts/microsoft.network/route-server-quagga/')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  If your artifacts are stored on a public repo or public storage account you can leave this blank.')
@secure()
param _artifactsLocationSasToken string = ''

var location_var = location
var vnetName_var = vnetName
var addressSpace1Prefix_var = addressSpace1Prefix
var subnet1Name_var = subnet1Name
var subnet1Prefix_var = subnet1Prefix
var subnet2Name_var = subnet2Name
var subnet2Prefix_var = subnet2Prefix
var subnet3Name_var = subnet3Name
var subnet3Prefix_var = subnet3Prefix
var subnet4Name_var = subnet4Name
var subnet4Prefix_var = subnet4Prefix
var gatewaysubnetPrefix_var = gatewaysubnetPrefix
var rsName = routeServerName
var peering1IP_var = peering1IP
var peering1ASN_var = peering1ASN
var rsBGPconnectionName_var = rsBGPconnectionName
var subnet_rs1_Id = resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName_var, 'RouteServerSubnet')
var vHubIPconfigName_var = vHubIPconfigName
var bgpConnectionName = '${rsName}/${rsBGPconnectionName_var}'
var rsPubIPName = '${rsName}-pubIP'
var vmName_var = vmName
var nicName = '${vmName_var}-nic'
var vmPubIPName = '${vmName_var}-pubIP'
var vmPrivIP_var = vmPrivIP
var imageReference = {
  publisher: 'canonical'
  offer: '0001-com-ubuntu-server-focal'
  sku: '20_04-lts'
  version: 'latest'
}
var vmSize_var = vmSize
var nsgName_var = nsgName
var scriptFolder = 'scripts'
var customScriptFilePath = uri(_artifactsLocation, '${scriptFolder}/quaggadeploy.sh${_artifactsLocationSasToken}')

resource nsg 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: nsgName_var
  location: location_var
  properties: {
    securityRules: [
      {
        name: 'SSH-rule'
        properties: {
          description: 'allow SSH'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'VirtualNetwork'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: vnetName_var
  location: location_var
  properties: {
    addressSpace: {
      addressPrefixes: [
        addressSpace1Prefix_var
      ]
    }
    subnets: [
      {
        name: subnet1Name_var
        properties: {
          addressPrefix: subnet1Prefix_var
        }
      }
      {
        name: subnet2Name_var
        properties: {
          addressPrefix: subnet2Prefix_var
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
      {
        name: subnet3Name_var
        properties: {
          addressPrefix: subnet3Prefix_var
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
      {
        name: subnet4Name_var
        properties: {
          addressPrefix: subnet4Prefix_var
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
      {
        name: 'GatewaySubnet'
        properties: {
          addressPrefix: gatewaysubnetPrefix_var
        }
      }
    ]
  }
}

resource rs 'Microsoft.Network/virtualHubs@2021-03-01' = {
  name: rsName
  location: location_var
  properties: {
    sku: 'Standard'
    allowBranchToBranchTraffic: true
  }
  dependsOn: [
    vnet
  ]
}

resource rsPubIP 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: rsPubIPName
  location: location_var
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource rsName_vHubIPconfig 'Microsoft.Network/virtualHubs/ipConfigurations@2021-03-01' = {
  parent: rs
  name: '${vHubIPconfigName_var}'
  properties: {
    privateIPAllocationMethod: 'Dynamic'
    subnet: {
      id: subnet_rs1_Id
    }
    publicIPAddress: {
      id: rsPubIP.id
    }
  }
}

resource bgpConnection 'Microsoft.Network/virtualHubs/bgpConnections@2021-03-01' = {
  name: bgpConnectionName
  properties: {
    peerIp: peering1IP_var
    peerAsn: peering1ASN_var
  }
  dependsOn: [
    rsName_vHubIPconfig
  ]
}

resource vmPubIP 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: vmPubIPName
  location: location_var
  sku: {
    name: 'Basic'
  }
  properties: {
    publicIPAllocationMethod: 'Dynamic'
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: nicName
  location: location_var
  properties: {
    ipConfigurations: [
      {
        name: 'ipconf-nic0'
        properties: {
          privateIPAllocationMethod: 'Static'
          privateIPAddress: vmPrivIP_var
          publicIPAddress: {
            id: vmPubIP.id
          }
          subnet: {
            id: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName_var, subnet4Name_var)
          }
        }
      }
    ]
    enableIPForwarding: true
  }
  dependsOn: [
    vnet
  ]
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName_var
  location: location_var
  properties: {
    hardwareProfile: {
      vmSize: vmSize_var
    }
    osProfile: {
      computerName: vmName_var
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: {
        publisher: imageReference.publisher
        offer: imageReference.offer
        sku: imageReference.sku
        version: imageReference.version
      }
      osDisk: {
        name: '${vmName_var}-OSdisk'
        caching: 'ReadWrite'
        createOption: 'FromImage'
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          properties: {
            primary: true
          }
          id: nic.id
        }
      ]
    }
  }
}

resource vmName_installQuagga 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'installQuagga'
  location: location_var
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.0'
    autoUpgradeMinorVersion: true
    settings: {
      fileUris: [
        customScriptFilePath
      ]
      commandToExecute: 'sh quaggadeploy.sh'
    }
  }
}
