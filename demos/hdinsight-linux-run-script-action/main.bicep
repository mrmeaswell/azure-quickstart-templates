@description('The virtual network\'s address range in CIDR notion. It must be contained in one of the standard private address spaces: 10.0.0.0/8, 172.160.0.0/12, or 192.168.0.0/16.')
param clusterVNetAddressSpace string = '10.0.0.0/16'

@description('The name of the subnet to create in the virtual network.')
param clusterVNetSubnetName string = 'default'

@description('The subnet\'s address range in CIDR notation. It must be contained by the address space of the virtual network.')
param clusterVNetSubnetAddressRange string = '10.0.0.0/24'

@description('The name of the HDInsight cluster to create.')
param clusterName string

@description('The type of HDInsight cluster to create.')
@allowed([
  'hadoop'
  'hbase'
])
param clusterType string = 'hadoop'

@description('These credentials can be used to submit jobs to the cluster and to log into cluster dashboards.')
param clusterLoginUserName string

@description('The password must be at least 10 characters in length and must contain at least one digit, one non-alphanumeric character, and one upper or lower case letter.')
@secure()
param clusterLoginPassword string

@description('These credentials can be used to remotely access the cluster and the edge node virtual machine.')
param sshUserName string

@description('The password must be at least 10 characters in length and must contain at least one digit, one non-alphanumeric character, and one upper or lower case letter.')
@secure()
param sshPassword string

@description('The name of the storage account to be created and be used as the cluster\'s storage.')
param clusterStorageAccountName string

@description('The number of nodes in the HDInsight cluster.')
param clusterWorkerNodeCount int = 4

@description('The base URI where artifacts required by this template are located including a trailing \'/\'')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated. Use the defaultValue if the staging location is not secured.')
@secure()
param _artifactsLocationSasToken string = ''

@description('A public http(s) uri that points to a script action which will set an environment variable on each node.')
param scriptActionUri string = uri(_artifactsLocation, 'setEnvVar.sh${_artifactsLocationSasToken}')

@description('Location for all resources.')
param location string = resourceGroup().location

@description('All nodes will be deployed using the specified hardware profile: D12(4 CPU Cores, 28GB of RAM), D13(8 CPU Cores, 56GB of RAM), D14(16 CPU Cores, 112 GB of RAM).')
@allowed([
  'Standard_D4_v3'
  'Standard_D8_v3'
  'Standard_D16_v3'
])
param clusterNodeSize string = 'Standard_D4_v3'

var defaultApiVersion = '2015-05-01-preview'
var clusterVNetName = '${clusterName}-vnet'

resource clusterVNet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: clusterVNetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        clusterVNetAddressSpace
      ]
    }
    subnets: [
      {
        name: clusterVNetSubnetName
        properties: {
          addressPrefix: clusterVNetSubnetAddressRange
        }
      }
    ]
  }
}

resource clusterStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: clusterStorageAccountName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
}

resource cluster 'Microsoft.HDInsight/clusters@2018-06-01-preview' = {
  name: clusterName
  location: location
  properties: {
    clusterVersion: '3.6'
    osType: 'Linux'
    clusterDefinition: {
      kind: clusterType
      configurations: {
        gateway: {
          'restAuthCredential.isEnabled': true
          'restAuthCredential.username': clusterLoginUserName
          'restAuthCredential.password': clusterLoginPassword
        }
      }
    }
    storageProfile: {
      storageaccounts: [
        {
          name: replace(
            replace(
              concat(reference(clusterStorageAccount.id, '2020-08-01-preview').primaryEndpoints.blob),
              'https:',
              ''
            ),
            '/',
            ''
          )
          isDefault: true
          container: clusterName
          key: listKeys(clusterStorageAccount.id, defaultApiVersion).key1
        }
      ]
    }
    computeProfile: {
      roles: [
        {
          name: 'headnode'
          targetInstanceCount: 2
          hardwareProfile: {
            vmSize: clusterNodeSize
          }
          osProfile: {
            linuxOperatingSystemProfile: {
              username: sshUserName
              password: sshPassword
            }
          }
          virtualNetworkProfile: {
            id: clusterVNet.id
            subnet: '${clusterVNet.id}/subnets/${clusterVNetSubnetName}'
          }
          scriptActions: [
            {
              name: 'setenvironmentvariableHeadNode'
              uri: scriptActionUri
              parameters: 'headnode'
            }
          ]
        }
        {
          name: 'workernode'
          targetInstanceCount: clusterWorkerNodeCount
          hardwareProfile: {
            vmSize: clusterNodeSize
          }
          osProfile: {
            linuxOperatingSystemProfile: {
              username: sshUserName
              password: sshPassword
            }
          }
          virtualNetworkProfile: {
            id: clusterVNet.id
            subnet: '${clusterVNet.id}/subnets/${clusterVNetSubnetName}'
          }
          scriptActions: [
            {
              name: 'setenvironmentvariableWorkerNode'
              uri: scriptActionUri
              parameters: 'workernode'
            }
          ]
        }
        {
          name: 'zookeepernode'
          targetInstanceCount: 3
          hardwareProfile: {
            vmSize: clusterNodeSize
          }
          osProfile: {
            linuxOperatingSystemProfile: {
              username: sshUserName
              password: sshPassword
            }
          }
          virtualNetworkProfile: {
            id: clusterVNet.id
            subnet: '${clusterVNet.id}/subnets/${clusterVNetSubnetName}'
          }
          scriptActions: [
            {
              name: 'setenvironmentvariableZookeeperNode'
              uri: scriptActionUri
              parameters: 'zookeepernode'
            }
          ]
        }
      ]
    }
  }
}

output vnet object = clusterVNet.properties
output cluster object = cluster.properties
