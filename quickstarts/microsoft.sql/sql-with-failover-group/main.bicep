@description('The name of the primary SQL Server.')
param sqlServerPrimaryName string

@description('The administrator username of the primary SQL Server.')
param sqlServerPrimaryAdminUsername string

@description('The administrator password of the primary SQL Server.')
@secure()
param sqlServerPrimaryAdminPassword string

@description('The name of the secondary SQL Server.')
param sqlServerSecondaryName string

@description('The location of the secondary SQL Server.')
param sqlServerSecondaryRegion string

@description('The administrator username of the secondary SQL Server.')
param sqlServerSecondaryAdminUsername string

@description('The administrator password of the secondary SQL Server.')
@secure()
param sqlServerSecondaryAdminPassword string

@description('The name of the failover group.')
param sqlFailoverGroupName string

@description('Location for all resources.')
param location string = resourceGroup().location

var sqlDatabaseName = 'MyData'
var sqlDatabaseServiceObjective = 'Basic'
var sqlDatabaseEdition = 'Basic'

resource sqlServerPrimary 'Microsoft.Sql/servers@2023-08-01' = {
  kind: 'v12.0'
  name: sqlServerPrimaryName
  location: location
  properties: {
    administratorLogin: sqlServerPrimaryAdminUsername
    administratorLoginPassword: sqlServerPrimaryAdminPassword
    version: '12.0'
  }
}

resource sqlServerPrimaryName_sqlFailoverGroup 'Microsoft.Sql/servers/failoverGroups@2023-08-01' = {
  parent: sqlServerPrimary
  name: '${sqlFailoverGroupName}'
  properties: {
    serverName: sqlServerPrimaryName
    partnerServers: [
      {
        id: sqlServerSecondary.id
      }
    ]
    readWriteEndpoint: {
      failoverPolicy: 'Automatic'
      failoverWithDataLossGracePeriodMinutes: 60
    }
    readOnlyEndpoint: {
      failoverPolicy: 'Disabled'
    }
    databases: [
      sqlServerPrimaryName_sqlDatabase.id
    ]
  }
}

resource sqlServerPrimaryName_sqlDatabase 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: sqlServerPrimary
  name: '${sqlDatabaseName}'
  location: location
  properties: {
    edition: sqlDatabaseEdition
    requestedServiceObjectiveName: sqlDatabaseServiceObjective
  }
}

resource sqlServerSecondary 'Microsoft.Sql/servers@2023-08-01' = {
  kind: 'v12.0'
  name: sqlServerSecondaryName
  location: sqlServerSecondaryRegion
  properties: {
    administratorLogin: sqlServerSecondaryAdminUsername
    administratorLoginPassword: sqlServerSecondaryAdminPassword
    version: '12.0'
  }
}
