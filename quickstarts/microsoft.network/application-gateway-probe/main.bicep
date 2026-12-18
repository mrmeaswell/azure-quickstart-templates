@description('Address prefix for the Virtual Network')
param addressPrefix string = '10.0.0.0/16'

@description('Subnet prefix')
param subnetPrefix string = '10.0.0.0/28'

@description('application gateway size')
@allowed([
  'Standard_Small'
  'Standard_Medium'
  'Standard_Large'
])
param applicationGatewaySize string = 'Standard_Medium'

@description('Number of instances')
@allowed([
  1
  2
  3
  4
  5
  6
  7
  8
  9
  10
])
param capacity int = 2

@description('Backend 1')
param backend1 string

@description('Probe Enabled')
param probeEnabled bool = true

@description('Status codes for which the backend is healthy.')
param healthyStatusCodes string

@description('Probe protocol to use.')
@allowed([
  'http'
  'https'
])
param probeProtocol string = 'http'

@description('Host header to send to the backend.')
param probeHost string

@description('Path invoked on the backend.')
param probePath string

@description('Interval between probes in seconds.')
param probeIntervalInSeconds int

@description('Timeout of a probe request in seconds.')
param probeTimeoutInSeconds int

@description('Maximum number of probe attempts until a backend is marked unhealthy.')
param probeUnhealthyThreshold int

@description('If set to true the host will be taken from the BackendHttpSettings or the backend address if BackendHttpSettings does not specify a custom host header.')
param probePickHostNameFromBackendHttpSettings bool

@description('Minimum number of servers that are kept in healthy state regardless of probe results.')
param probeMinServersAvailable int

@description('Location for all resources.')
param location string = resourceGroup().location

var applicationGatewayName = 'applicationGateway1'
var publicIPAddressName = 'publicIp1'
var virtualNetworkName = 'virtualNetwork1'
var subnetName = 'appGatewaySubnet'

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

resource applicationGateway 'Microsoft.Network/applicationGateways@2024-01-01' = {
  name: applicationGatewayName
  location: location
  properties: {
    sku: {
      name: applicationGatewaySize
      tier: 'Standard'
      capacity: capacity
    }
    gatewayIPConfigurations: [
      {
        name: 'appGatewayIpConfig'
        properties: {
          subnet: {
            id: resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, subnetName)
          }
        }
      }
    ]
    frontendIPConfigurations: [
      {
        name: 'appGatewayFrontendIP'
        properties: {
          publicIPAddress: {
            id: publicIPAddress.id
          }
        }
      }
    ]
    frontendPorts: [
      {
        name: 'appGatewayFrontendPort'
        properties: {
          port: 80
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'appGatewayBackendPool'
        properties: {
          backendAddresses: [
            {
              ipAddress: backend1
            }
          ]
        }
      }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'appGatewayBackendHttpSettings'
        properties: {
          port: 80
          protocol: 'Http'
          cookieBasedAffinity: 'Disabled'
          probeEnabled: probeEnabled
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', applicationGatewayName, 'Probe1')
          }
        }
      }
    ]
    httpListeners: [
      {
        name: 'appGatewayHttpListener'
        properties: {
          frontendIPConfiguration: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendIPConfigurations',
              applicationGatewayName,
              'appGatewayFrontendIP'
            )
          }
          frontendPort: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendPorts',
              applicationGatewayName,
              'appGatewayFrontendPort'
            )
          }
          protocol: 'Http'
        }
      }
    ]
    requestRoutingRules: [
      {
        name: 'rule1'
        properties: {
          ruleType: 'Basic'
          httpListener: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/httpListeners',
              applicationGatewayName,
              'appGatewayHttpListener'
            )
          }
          backendAddressPool: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendAddressPools',
              applicationGatewayName,
              'appGatewayBackendPool'
            )
          }
          backendHttpSettings: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendHttpSettingsCollection',
              applicationGatewayName,
              'appGatewayBackendHttpSettings'
            )
          }
        }
      }
    ]
    probes: [
      {
        name: 'Probe1'
        properties: {
          protocol: probeProtocol
          path: probePath
          host: probeHost
          interval: probeIntervalInSeconds
          timeout: probeTimeoutInSeconds
          unhealthyThreshold: probeUnhealthyThreshold
          minServers: probeMinServersAvailable
          match: {
            statusCodes: [
              healthyStatusCodes
            ]
          }
          pickHostNameFromBackendHttpSettings: probePickHostNameFromBackendHttpSettings
        }
      }
    ]
  }
  dependsOn: [
    virtualNetwork
  ]
}
