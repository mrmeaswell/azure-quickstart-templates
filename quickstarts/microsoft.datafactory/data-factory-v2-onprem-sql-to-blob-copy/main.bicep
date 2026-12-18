@description('Name of the data factory. Must be globally unique.')
param dataFactoryName string

@description('Location of the data factory.')
@allowed([
  'East US'
  'East US 2'
  'West Europe'
  'Southeast Asia'
])
param dataFactoryLocation string

@description('Connnection string for the on-premsies SQL Server database.')
param onPremSqlServerConnectionString string

@description('Name of the target table in the Azure SQL database.')
param sqlTableName string

@description('Name of the blob container in the Azure Storage account.')
param blobContainer string

@description('The folder in the blob container to which the data is copied.')
param outputBlobFolder string

@description('Storage AccountName')
param storageAccountName string

var azureStorageLinkedServiceName = 'Tutorial3-AzureStorageLinkedService'
var selfHostedIRName = 'Tutorial3-SelfHostedIR'
var onPremSqlServerLinkedServiceName = 'Tutorial3-OnPremSqlServerLinkedService'
var inputDatasetName = 'Tutorial3-InputBlobDataset'
var outputDatasetName = 'Tutorial3-OutputSqlDataset'
var pipelineName = 'Tutorial3-CopyFromOnPremSqlToBlobPipeline'
var storageAccountId = resourceId('Microsoft.Storage/storageAccounts', storageAccountName)

resource dataFactory 'Microsoft.DataFactory/factories@2018-06-01' = {
  name: dataFactoryName
  location: dataFactoryLocation
  properties: {}
}

resource dataFactoryName_azureStorageLinkedService 'Microsoft.DataFactory/factories/linkedservices@2018-06-01' = {
  parent: dataFactory
  name: '${azureStorageLinkedServiceName}'
  properties: {
    type: 'AzureStorage'
    description: 'Azure Storage linked service'
    typeProperties: {
      connectionString: {
        value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccountName};AccountKey=${listKeys(storageAccountId,'2021-01-01').keys[0].value}'
        type: 'SecureString'
      }
    }
  }
}

resource dataFactoryName_selfHostedIR 'Microsoft.DataFactory/factories/integrationRuntimes@2018-06-01' = {
  parent: dataFactory
  name: '${selfHostedIRName}'
  properties: {
    type: 'SelfHosted'
  }
}

resource dataFactoryName_onPremSqlServerLinkedService 'Microsoft.DataFactory/factories/linkedServices@2018-06-01' = {
  parent: dataFactory
  name: '${onPremSqlServerLinkedServiceName}'
  properties: {
    type: 'SqlServer'
    typeProperties: {
      connectionString: {
        type: 'SecureString'
        value: onPremSqlServerConnectionString
      }
    }
    connectVia: {
      referenceName: selfHostedIRName
      type: 'IntegrationRuntimeReference'
    }
  }
  dependsOn: [
    dataFactoryName_selfHostedIR
  ]
}

resource dataFactoryName_inputDataset 'Microsoft.DataFactory/factories/datasets@2018-06-01' = {
  parent: dataFactory
  name: '${inputDatasetName}'
  properties: {
    linkedServiceName: {
      referenceName: onPremSqlServerLinkedServiceName
      type: 'LinkedServiceReference'
    }
    type: 'SqlServerTable'
    typeProperties: {
      tableName: sqlTableName
    }
  }
  dependsOn: [
    dataFactoryName_onPremSqlServerLinkedService
  ]
}

resource dataFactoryName_outputDataset 'Microsoft.DataFactory/factories/datasets@2018-06-01' = {
  parent: dataFactory
  name: '${outputDatasetName}'
  properties: {
    linkedServiceName: {
      referenceName: azureStorageLinkedServiceName
      type: 'LinkedServiceReference'
    }
    type: 'AzureBlob'
    typeProperties: {
      fileName: '@CONCAT(pipeline().RunId, \'.txt\')'
      folderPath: '${blobContainer}\\${outputBlobFolder}'
    }
  }
  dependsOn: [
    dataFactoryName_azureStorageLinkedService
  ]
}

resource dataFactoryName_pipeline 'Microsoft.DataFactory/factories/pipelines@2018-06-01' = {
  parent: dataFactory
  name: '${pipelineName}'
  properties: {
    activities: [
      {
        type: 'Copy'
        typeProperties: {
          source: {
            type: 'BlobSource'
            recursive: true
          }
          sink: {
            type: 'SqlSink'
            writeBatchSize: 10000
          }
        }
        name: 'MyCopyActivity'
        inputs: [
          {
            referenceName: inputDatasetName
            type: 'DatasetReference'
          }
        ]
        outputs: [
          {
            referenceName: outputDatasetName
            type: 'DatasetReference'
          }
        ]
      }
    ]
  }
  dependsOn: [
    dataFactoryName_inputDataset
    dataFactoryName_outputDataset
  ]
}
