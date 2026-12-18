@description('The name of the HDInsight cluster to create.')
param clusterName string

@description('These credentials can be used to submit jobs to the cluster, log into cluster dashboards, log into Ambari, and SSH into the cluster.')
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

@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

var clusterType = 'hadoop'
var clusterVnetSubnetName = '${clusterName}-subnet'
var clusterVnetAddressSpace = '172.16.228.0/23'
var clusterVNetSubnetAddressRange = '172.16.229.0/24'
var clusterStorageAccountName = take('store${clusterName}', 24)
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
  kind: 'Storage'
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
      componentVersion: {
        Spark: '2.3'
      }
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
          name: replace(replace(clusterStorageAccount.properties.primaryEndpoints.blob, 'https://', ''), '/', '')
          isDefault: true
          container: clusterName
          key: listKeys(clusterStorageAccount.id, '2019-04-01').keys[0].value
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
            subnet: resourceId('Microsoft.Network/virtualNetworks/subnets', clusterVNetName, clusterVnetSubnetName)
          }
          scriptActions: [
            {
              name: 'Apache Spark 1.4.1'
              uri: uri(_artifactsLocation, 'spark141-installer-v04.sh${_artifactsLocationSasToken}')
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
            subnet: resourceId('Microsoft.Network/virtualNetworks/subnets', clusterVNetName, clusterVnetSubnetName)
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
            subnet: resourceId('Microsoft.Network/virtualNetworks/subnets', clusterVNetName, clusterVnetSubnetName)
          }
        }
      ]
    }
  }
}

output vnet object = clusterVNet.properties
output cluster object = cluster.properties
