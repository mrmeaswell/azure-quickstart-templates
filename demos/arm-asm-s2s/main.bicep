@description('Name for gateway connected to other VNet/on-prem network')
param localGatewayName string

@description('Public IP address for the gateway to connect to (from other VNet/on-prem)')
param localGatewayIpAddress string

@description('CIDR block for remote network')
param localGatewayAddressPrefix string

@description('Name for new virtual network')
param virtualNetworkName string

@description('Name for new virtual network')
param addressPrefix string

@description('Name for VM subnet in the new VNet')
param subnet1Name string = 'Subnet1'

@description('Name for gateway subnet in new VNet')
@allowed([
  'GatewaySubnet'
])
param gatewaySubnet string = 'GatewaySubnet'

@description('CIDR block for VM subnet')
param subnet1Prefix string

@description('CIDR block for gateway subnet')
param gatewaySubnetPrefix string

@description('Name for public IP object used for the new gateway')
param gatewayPublicIPName string

@description('Name for the new gateway')
param gatewayName string

@description('Location where resources reside.')
param location string = resourceGroup().location

var gatewaySubnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets/', virtualNetworkName, gatewaySubnet)

resource localGateway 'Microsoft.Network/localNetworkGateways@2024-01-01' = {
  name: localGatewayName
  location: location
  properties: {
    localNetworkAddressSpace: {
      addressPrefixes: [
        localGatewayAddressPrefix
      ]
    }
    gatewayIpAddress: localGatewayIpAddress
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
        name: subnet1Name
        properties: {
          addressPrefix: subnet1Prefix
        }
      }
      {
        name: gatewaySubnet
        properties: {
          addressPrefix: gatewaySubnetPrefix
        }
      }
    ]
  }
}

resource gatewayPublicIP 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: gatewayPublicIPName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
  }
}

resource gateway 'Microsoft.Network/virtualNetworkGateways@2024-01-01' = {
  name: gatewayName
  location: location
  properties: {
    ipConfigurations: [
      {
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: gatewaySubnetRef
          }
          publicIPAddress: {
            id: gatewayPublicIP.id
          }
        }
        name: 'vnetGatewayConfig'
      }
    ]
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    enableBgp: false
  }
  dependsOn: [
    virtualNetwork
  ]
}
