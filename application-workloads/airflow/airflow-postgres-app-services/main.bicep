@description('Name of Airflow web app')
param airflowWebAppName string

@description('Database administrator login name')
@minLength(1)
param administratorLogin string

@description('Database administrator password')
@minLength(8)
@maxLength(128)
@secure()
param administratorLoginPassword string

@description('Azure database for PostgreSQL compute capacity in vCores (1, 2, 4, 8, 16, 32)')
@allowed([
  1
  2
  4
  8
  16
  32
])
param databaseSkuCapacity int = 1

@description('Azure database for PostgreSQL sku name ')
@allowed([
  'GP_Gen5_2'
  'GP_Gen5_4'
  'GP_Gen5_8'
  'GP_Gen5_16'
  'GP_Gen5_32'
  'MO_Gen5_2'
  'MO_Gen5_4'
  'MO_Gen5_8'
  'MO_Gen5_16'
  'MO_Gen5_32'
  'B_Gen5_1'
  'B_Gen5_2'
])
param databaseSkuName string = 'B_Gen5_1'

@description('Azure database for PostgreSQL Sku Size ')
@allowed([
  102400
  51200
  10240
  5120
])
param databaseSkuSizeMB int = 5120

@description('Azure database for PostgreSQL pricing tier')
@allowed([
  'GeneralPurpose'
  'MemoryOptimized'
  'Basic'
])
param databaseSkuTier string = 'Basic'

@description('Azure database for PostgreSQL sku family')
param databaseskuFamily string = 'Gen5'

@description('PostgreSQL version')
@allowed([
  '9.5'
  '9.6'
  '10'
  '11'
])
param postgresqlVersion string = '11'

@description('Location for all resources.')
param location string = resourceGroup().location

var databaseName = '${airflowWebAppName}database'
var serverName = '${airflowWebAppName}pgserver'
var hostingPlanName = '${airflowWebAppName}serviceplan'

resource hostingPlan 'Microsoft.Web/serverfarms@2020-06-01' = {
  name: hostingPlanName
  location: location
  sku: {
    tier: 'Standard'
    name: 'S1'
  }
  properties: {
    name: hostingPlanName
    workerSize: '1'
    reserved: true
    numberOfWorkers: 1
  }
}

resource airflowWebApp 'Microsoft.Web/sites@2018-11-01' = {
  name: airflowWebAppName
  location: location
  properties: {
    serverFarmId: hostingPlan.id
    name: airflowWebAppName
    siteConfig: {
      linuxFxVersion: 'DOCKER|puckel/docker-airflow:latest'
      requestTracingEnabled: true
      httpLoggingEnabled: true
      detailedErrorLoggingEnabled: true
      autoHealEnabled: true
    }
    httpsOnly: true
  }
}

resource airflowWebAppName_appsettings 'Microsoft.Web/sites/config@2019-08-01' = {
  parent: airflowWebApp
  name: 'appsettings'
  tags: {
    displayName: 'Airflow App Settings'
  }
  properties: {
    AIRFLOW__CORE__SQL_ALCHEMY_CONN: 'postgresql://${administratorLogin}@${server.properties.fullyQualifiedDomainName}:${administratorLoginPassword}@${server.properties.fullyQualifiedDomainName}:5432/${databaseName}'
    AIRFLOW__CORE__SQL_ALCHEMY_POOL_SIZE: 20
    AIRFLOW__CORE__LOAD_EXAMPLES: 'true'
    AIRFLOW__CORE__EXECUTOR: 'LocalExecutor'
    WEBSITES_ENABLE_APP_SERVICE_STORAGE: 'true'
  }
}

resource server 'Microsoft.DBforPostgreSQL/servers@2017-12-01' = {
  name: serverName
  location: location
  sku: {
    name: databaseSkuName
    tier: databaseSkuTier
    capacity: databaseSkuCapacity
    size: databaseSkuSizeMB
    family: databaseskuFamily
  }
  properties: {
    version: postgresqlVersion
    administratorLogin: administratorLogin
    administratorLoginPassword: administratorLoginPassword
    storageMB: databaseSkuSizeMB
  }
}

resource serverName_serverName_firewall 'Microsoft.DBforPostgreSQL/servers/firewallrules@2017-12-01' = {
  parent: server
  name: '${serverName}firewall'
  location: location
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '255.255.255.255'
  }
}

resource serverName_database 'Microsoft.DBforPostgreSQL/servers/databases@2017-12-01' = {
  parent: server
  name: '${databaseName}'
  properties: {
    charset: 'utf8'
    collation: 'English_United States.1252'
  }
}
