@description('The name of the HDInsight cluster to create.')
param clusterName string

@description('These credentials can be used to submit jobs to the cluster, log into cluster dashboards, log into Ambari, and SSH into the cluster. ')
param loginUsername string

@description('The password must be at least 10 characters in length and must contain at least one digit, one non-alphanumeric character, and one upper or lower case letter.')
@secure()
param loginPassword string

@description('All nodes will be deployed using the specified hardware profile: D12(4 CPU Cores, 28GB of RAM), D13(8 CPU Cores, 56GB of RAM), D14(16 CPU Cores, 112 GB of RAM).')
@allowed([
  'Standard_D4_v3'
  'Standard_D8_v3'
  'Standard_D16_v3'
])
param clusterNodeSize string = 'Standard_D4_v3'

@description('The number of worker nodes in the HDInsight cluster.')
param clusterWorkerNodeCount int = 2

@description('Location for all resources.')
param location string = resourceGroup().location

@description('The base URI where artifacts required by this template are located including a trailing \'/\'')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated. Use the defaultValue if the staging location is not secured.')
@secure()
param _artifactsLocationSasToken string = ''

var defaultApiVersion = '2015-06-15'
var clusterType = 'hadoop'
var clusterVnetSubnetName = '${clusterName}-subnet'
var clusterVnetAddressSpace = '172.16.228.0/23'
var clusterVNetSubnetAddressRange = '172.16.229.0/24'
var clusterStorageAccountName = '${clusterName}storeacc'
var clusterVNetName = '${clusterName}-vnet'

resource clusterVNet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: clusterVNetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        clusterVnetAddressSpace
      ]
    }
    subnets: [
      {
        name: clusterVnetSubnetName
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
          'restAuthCredential.username': loginUsername
          'restAuthCredential.password': loginPassword
        }
        'hive-site': {
          'hive.metastore.client.connect.retry.delay': '5'
          'hive.execution.engine': 'mr'
          'hive.security.authorization.manager': 'org.apache.hadoop.hive.ql.security.authorization.DefaultHiveAuthorizationProvider'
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
              username: loginUsername
              password: loginPassword
            }
          }
          virtualNetworkProfile: {
            id: clusterVNet.id
            subnet: '${clusterVNet.id}/subnets/${clusterVnetSubnetName}'
          }
          scriptActions: [
            {
              name: 'Genome Analysis Platform -- ADAM'
              uri: uri(_artifactsLocation, 'adam-installer-v03.sh${_artifactsLocationSasToken}')
              parameters: ''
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
              username: loginUsername
              password: loginPassword
            }
          }
          virtualNetworkProfile: {
            id: clusterVNet.id
            subnet: '${clusterVNet.id}/subnets/${clusterVnetSubnetName}'
          }
        }
        {
          name: 'zookeepernode'
          targetInstanceCount: 3
          hardwareProfile: {
            vmSize: clusterNodeSize
          }
          osProfile: {
            linuxOperatingSystemProfile: {
              username: loginUsername
              password: loginPassword
            }
          }
          virtualNetworkProfile: {
            id: clusterVNet.id
            subnet: '${clusterVNet.id}/subnets/${clusterVnetSubnetName}'
          }
        }
      ]
    }
  }
}

output vnet object = clusterVNet.properties
output cluster object = cluster.properties
