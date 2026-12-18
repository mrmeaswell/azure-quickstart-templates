@description('Name of the data factory. Must be globally unique.')
param dataFactoryName string

@description('Location of the data factory.')
@allowed([
  'East US'
  'East US 2'
  'West Europe'
  'Southeast Asia'
])
param dataFactoryLocation string = 'East US'

@description('Connection string for the Azure Storage account.')
@secure()
param AzureStorage_connectionString string

@description('Name of the blob container in the Azure Storage account.')
param blobContainer string

@description('The folder in the blob container that has the input file.')
param inputBlobFolder string

@description('Name of the input file/blob.')
param inputBlobName string

@description('Connnection string for the Azure SQL database.')
param AzureSqlDatabase_connectionString string

@description('Name of the target table in the Azure SQL database.')
param sqlTableName string

var azureStorageLinkedServiceName = 'Tutorial2-AzureStorageLinkedService'
var azureSqlDatabaseLinkedServiceName = 'Tutorial2-AzureSqlDatabaseLinkedService'
var inputDatasetName = 'Tutorial2-InputBlobDataset'
var outputDatasetName = 'Tutorial2-OutputSqlDataset'
var pipelineName = 'Tutorial2-CopyFromBlobToSqlPipeline'

resource dataFactory 'Microsoft.DataFactory/factories@2017-09-01-preview' = {
  name: dataFactoryName
  location: dataFactoryLocation
  properties: {}
}

resource dataFactoryName_azureStorageLinkedService 'Microsoft.DataFactory/factories/linkedservices@2017-09-01-preview' = {
  parent: dataFactory
  name: '${azureStorageLinkedServiceName}'
  properties: {
    type: 'AzureStorage'
    description: 'Azure Storage linked service'
    typeProperties: {
      connectionString: {
        value: AzureStorage_connectionString
        type: 'SecureString'
      }
    }
  }
}

resource dataFactoryName_azureSqlDatabaseLinkedService 'Microsoft.DataFactory/factories/linkedservices@2017-09-01-preview' = {
  parent: dataFactory
  name: '${azureSqlDatabaseLinkedServiceName}'
  properties: {
    type: 'AzureSqlDatabase'
    description: 'Azure SQL Database linked service'
    typeProperties: {
      connectionString: {
        value: AzureSqlDatabase_connectionString
        type: 'SecureString'
      }
    }
  }
}

resource dataFactoryName_inputDataset 'Microsoft.DataFactory/factories/datasets@2017-09-01-preview' = {
  parent: dataFactory
  name: '${inputDatasetName}'
  properties: {
    type: 'AzureBlob'
    structure: [
      {
        name: 'Prop_0'
        type: 'string'
      }
      {
        name: 'Prop_1'
        type: 'string'
      }
    ]
    typeProperties: {
      format: {
        type: 'TextFormat'
        columnDelimiter: ','
        nullValue: '\\N'
        treatEmptyAsNull: false
        firstRowAsHeader: false
      }
      folderPath: '${blobContainer}/${inputBlobFolder}/'
      fileName: inputBlobName
    }
    linkedServiceName: {
      referenceName: azureStorageLinkedServiceName
      type: 'LinkedServiceReference'
    }
  }
  dependsOn: [
    dataFactoryName_azureStorageLinkedService
  ]
}

resource dataFactoryName_outputDataset 'Microsoft.DataFactory/factories/datasets@2017-09-01-preview' = {
  parent: dataFactory
  name: '${outputDatasetName}'
  properties: {
    type: 'AzureSqlTable'
    structure: [
      {
        name: 'FirstName'
        type: 'string'
      }
      {
        name: 'LastName'
        type: 'string'
      }
    ]
    typeProperties: {
      tableName: sqlTableName
    }
    linkedServiceName: {
      referenceName: azureSqlDatabaseLinkedServiceName
      type: 'LinkedServiceReference'
    }
  }
  dependsOn: [
    dataFactoryName_azureSqlDatabaseLinkedService
  ]
}

resource dataFactoryName_pipeline 'Microsoft.DataFactory/factories/pipelines@2017-09-01-preview' = {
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
