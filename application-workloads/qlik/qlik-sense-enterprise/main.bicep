@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

@description('Name of virtual machine to create. Has to be unique in subscription.')
param virtualMachineName string = 'qlik-sense'

@description('Username for the Virtual Machine.')
param adminUsername string

@description('Password for the Virtual Machine.')
@secure()
param adminPassword string

@description('Unique DNS Name for the Public IP used to access the Virtual Machine.')
param dnsLabelPrefix string

@description('Version of Qlik Sense to provision.')
@allowed([
  'Qlik Sense November 2017'
  'Qlik Sense September 2017 Patch 1'
  'Qlik Sense September 2017'
  'Qlik Sense June 2017 Patch 3'
  'Qlik Sense June 2017 Patch 2'
  'Qlik Sense June 2017 Patch 1'
  'Qlik Sense June 2017'
  'Qlik Sense 3.2 SR5'
  'Qlik Sense 3.2 SR4'
])
param qlikSenseVersion string = 'Qlik Sense November 2017'

@description('User to run the Qlik Sense services.')
param qlikSenseServiceAccount string = 'qService'

@description('Password for the Qlik Sense service account.')
@minLength(12)
@secure()
param qlikSenseServiceAccountPassword string

@description('Password for the Qlik Sense Repository user.')
@secure()
param qlikSenseRepositoryPassword string

@description('Password for the Qlik Sense Repository user. Replace with your license details to license server during provisioning.')
param qlikSenseSerial string = 'defaultValue'

@description('Control key for Qlik Sense license. Replace with your license details to license server during provisioning.')
@secure()
param qlikSenseControl string

@description('Organization owner of license. Replace with your license details to license server during provisioning.')
param qlikSenseOrganization string = 'defaultValue'

@description('Name of licensed organization. Replace with your license details to license server during provisioning.')
param qlikSenseName string = 'defaultValue'

@description('Size of VM to be created. Recommended start size is Standard_DS3_V2')
@allowed([
  'Standard_D2s_v5'
  'Standard_D2s_v5'
  'Standard_D4s_v5'
  'Standard_D8s_v5'
  'Standard_D16s_v5'
  'Standard_D4s_v5'
  'Standard_D4s_v5'
  'Standard_D8s_v5'
  'Standard_D16s_v5'
  'Standard_D32s_v3'
])
param virtualMachineSize string = 'Standard_D4s_v5'

@description('The Windows version for the VM. This will pick a fully patched image of this given Windows version.')
@allowed([
  '2012-Datacenter'
  '2022-Datacenter'
  '2016-Datacenter-with-Containers'
  '2022-Datacenter'
])
param windowsOSVersion string = '2022-Datacenter'

@description('Location for all resources.')
param location string = resourceGroup().location

var storageAccountName = '${uniqueString(resourceGroup().id)}sawinvm'
var nicName = 'myVMNic'
var addressPrefix = '10.0.0.0/16'
var subnetName = 'Subnet'
var subnetPrefix = '10.0.0.0/24'
var publicIPAddressName = 'myPublicIP'
var vmName = virtualMachineName
var virtualNetworkName = 'MyVNET'
var networkSecurityGroupName = 'qlikSenseSecurityGroup'
var subnetRef = resourceId('Microsoft.Network/virtualNetworks/subnets', virtualNetworkName, subnetName)
var scriptBootStrapFileName = 'qs-bootstrap.ps1'

resource networkSecurityGroup 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: networkSecurityGroupName
  location: location
  tags: {
    displayName: networkSecurityGroupName
  }
  properties: {
    securityRules: [
      {
        name: 'http'
        properties: {
          description: 'http endpoint'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'httpAuth'
        properties: {
          description: 'http Windows Auth endpoint'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '4248'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 1100
          direction: 'Inbound'
        }
      }
      {
        name: 'https'
        properties: {
          description: 'https endpoint'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 1200
          direction: 'Inbound'
        }
      }
      {
        name: 'httpsAuth'
        properties: {
          description: 'https Windows Auth endpoint'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '4244'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 1300
          direction: 'Inbound'
        }
      }
      {
        name: 'rdp'
        properties: {
          description: 'rdp endpoint'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 200
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'Storage'
  properties: {}
}

resource publicIPAddress 'Microsoft.Network/publicIPAddresses@2024-01-01' = {
  name: publicIPAddressName
  location: location
  properties: {
    publicIPAllocationMethod: 'Dynamic'
    dnsSettings: {
      domainNameLabel: dnsLabelPrefix
    }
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
          networkSecurityGroup: {
            id: networkSecurityGroup.id
          }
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
            id: subnetRef
          }
        }
      }
    ]
  }
  dependsOn: [
    virtualNetwork
  ]
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  properties: {
    hardwareProfile: {
      vmSize: virtualMachineSize
    }
    osProfile: {
      computerName: vmName
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: {
        publisher: 'MicrosoftWindowsServer'
        offer: 'WindowsServer'
        sku: windowsOSVersion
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
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: true
        storageUri: storageAccount.properties.primaryEndpoints.blob
      }
    }
  }
}

resource vmName_qlikSenseBootstrap 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vm
  name: 'qlikSenseBootstrap'
  location: location
  tags: {
    displayName: 'QlikSenseBootstrap'
  }
  properties: {
    publisher: 'Microsoft.Compute'
    type: 'CustomScriptExtension'
    typeHandlerVersion: '1.9'
    autoUpgradeMinorVersion: true
    settings: {
      fileUris: [
        uri(_artifactsLocation, 'scripts/qs-bootstrap.ps1${_artifactsLocationSasToken}')
        uri(_artifactsLocation, 'scripts/qs-install.ps1${_artifactsLocationSasToken}')
      ]
    }
    protectedSettings: {
      commandToExecute: 'powershell -noninteractive -ExecutionPolicy Bypass -file .\\Scripts\\${scriptBootStrapFileName} "${adminUsername}" "${adminPassword}" "${qlikSenseServiceAccount}" "${qlikSenseServiceAccountPassword}" "${qlikSenseRepositoryPassword}" "${qlikSenseVersion}" "${qlikSenseSerial}" "${qlikSenseControl}" "${qlikSenseOrganization}" "${qlikSenseName}" "${_artifactsLocation}"'
    }
  }
}

output hostname string = publicIPAddress.properties.dnsSettings.fqdn
