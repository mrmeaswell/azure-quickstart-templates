@description('The name of the HDInsight cluster to create. This must be unique, less than 59 characters, can contain letters, numbers, and hyphens (the first and last characters must be a letter or number).  The name cannot contain a reserved keyword.')
param clusterName string

@description('These credentials can be used to submit jobs to the cluster and to log into cluster dashboards. The cluster login username must be 2-20 characters and consist of digits, lowercase letters, and/or the following special characters: (!#$%&\'()-^_`{}~).  The name cannot contain a reserved keyword.')
@minLength(2)
@maxLength(20)
param clusterLoginUserName string = 'admin'

@description('The password must be at least 10 characters in length and must contain at least one digit, one upper case letter, one lower case letter, and one non-alphanumeric character.  The following characters are not allowed (single-quote, double-quote, backslash, right-bracket, full-stop). Also, the password must not contain 3 consecutive characters from the cluster username or SSH username.')
@minLength(10)
@secure()
param clusterLoginPassword string

@description('These credentials can be used to remotely access the cluster. The SSH username can only consist of digits, upper or lowercase letters, and/or the following special characters (%&\'^_`{}~). Also, it cannot be the same as the cluster login username or a reserved word.')
@minLength(2)
param sshUserName string = 'sshuser'

@description('SSH password must be 6-72 characters long and must contain at least one digit, one upper case letter, and one lower case letter.  It must not contain any 3 consecutive characters from the SSH username.')
@minLength(6)
@maxLength(72)
@secure()
param sshPassword string

@description('This is the headnode Azure Virtual Machine size, and will affect the cost. If you don\'t know, just leave the default value.')
@allowed([
  'Standard_D4s_v5'
  'Standard_A8_v2'
  'Standard_E2_v3'
  'Standard_E4_v3'
  'Standard_E8_v3'
  'Standard_E16_v3'
  'Standard_E20_v3'
  'Standard_E32_v3'
  'Standard_E48_v3'
])
param HeadNodeVirtualMachineSize string = 'Standard_E4_v3'

@description('This is the worerdnode Azure Virtual Machine size, and will affect the cost. If you don\'t know, just leave the default value.')
@allowed([
  'Standard_D4s_v5'
  'Standard_A8_v2'
  'Standard_E2_v3'
  'Standard_E4_v3'
  'Standard_E8_v3'
  'Standard_E16_v3'
  'Standard_E20_v3'
  'Standard_E32_v3'
  'Standard_E48_v3'
])
param WorkerNodeVirtualMachineSize string = 'Standard_E8_v3'

@description('These credentials can be used to access the Azure SQL database.')
param sqlAdminLogin string = 'sqluser'

@description('The password can be used to access the SQL database.')
@secure()
param sqlAdminPassword string

@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

@description('The backpac for configure the database and tables for the Use Sqoop in HDInsight tutorial.')
param bacpacFileName string = 'SqoopTutorial-2016-2-23-11-2.bacpac'

@description('Location for all resources.')
param location string = resourceGroup().location

var defaultStorageAccount = {
  name: uniqueString(resourceGroup().id)
  type: 'Standard_LRS'
}
var sqlDatabase = {
  serverName: '${clusterName}dbserver'
  databaseName: '${clusterName}db'
}

resource defaultStorageAccount_name 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: defaultStorageAccount.name
  location: location
  sku: {
    name: defaultStorageAccount.type
  }
  kind: 'StorageV2'
  properties: {}
}

resource cluster 'Microsoft.HDInsight/clusters@2018-06-01-preview' = {
  name: clusterName
  location: location
  properties: {
    clusterVersion: '4.0'
    osType: 'Linux'
    clusterDefinition: {
      kind: 'hadoop'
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
            replace(reference(defaultStorageAccount_name.id, '2021-04-01').primaryEndpoints.blob, 'https://', ''),
            '/',
            ''
          )
          isDefault: true
          container: clusterName
          key: listKeys(defaultStorageAccount_name.id, '2021-04-01').keys[0].value
        }
      ]
    }
    computeProfile: {
      roles: [
        {
          name: 'headnode'
          targetInstanceCount: 2
          hardwareProfile: {
            vmSize: HeadNodeVirtualMachineSize
          }
          osProfile: {
            linuxOperatingSystemProfile: {
              username: sshUserName
              password: sshPassword
            }
          }
        }
        {
          name: 'workernode'
          targetInstanceCount: 2
          hardwareProfile: {
            vmSize: WorkerNodeVirtualMachineSize
          }
          osProfile: {
            linuxOperatingSystemProfile: {
              username: sshUserName
              password: sshPassword
            }
          }
        }
      ]
    }
  }
}

resource sqlDatabase_server 'Microsoft.Sql/servers@2023-08-01' = {
  name: sqlDatabase.serverName
  location: location
  tags: {
    displayName: 'SqlServer'
  }
  properties: {
    administratorLogin: sqlAdminLogin
    administratorLoginPassword: sqlAdminPassword
    version: '12.0'
  }
}

resource sqlDatabase_serverName_sqlDatabase_database 'Microsoft.Sql/servers/databases@2023-08-01' = {
  name: '${sqlDatabase.serverName}/${sqlDatabase.databaseName}'
  location: location
  tags: {
    displayName: 'Database'
  }
  properties: {
    edition: 'Basic'
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    maxSizeBytes: 1073741824
    requestedServiceObjectiveName: 'Basic'
  }
  dependsOn: [
    sqlDatabase_server
  ]
}

resource sqlDatabase_serverName_sqlDatabase_databaseName_Import 'Microsoft.Sql/servers/databases/extensions@2023-08-01' = {
  name: '${sqlDatabase.serverName}/${sqlDatabase.databaseName}/Import'
  properties: {
    operationMode: 'Import'
    storageKey: _artifactsLocationSasToken
    storageKeyType: 'SharedAccessKey'
    administratorLogin: sqlAdminLogin
    administratorLoginPassword: sqlAdminPassword
    storageUri: uri(_artifactsLocation, 'Bacpac/${bacpacFileName}')
  }
  dependsOn: [
    sqlDatabase_serverName_sqlDatabase_database
  ]
}

resource sqlDatabase_serverName_AllowAllAzureIps 'Microsoft.Sql/servers/firewallrules@2023-08-01' = {
  name: '${sqlDatabase.serverName}/AllowAllAzureIps'
  location: location
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
  dependsOn: [
    sqlDatabase_server
  ]
}

output storage object = defaultStorageAccount_name.properties
output cluster object = cluster.properties
output sqlSvrFqdn string = sqlDatabase_server.properties.fullyQualifiedDomainName
