@description('Create new or refer to an existing Log Analytic Workspace')
param omsLogAnalyticsWorkspaceName string

@description('Use an existing Automation account or create a new')
param omsAutomationAccountName string

@description('Location for all resources.')
param location string = resourceGroup().location

@description('GUID for the schedule creation - create a unique before deploy')
param ingestScheduleGuid string

@description('The base URI where artifacts required by this template are located including a trailing \'/\'')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated. Use the defaultValue if the staging location is not secured.')
@secure()
param _artifactsLocationSasToken string = ''

@description('Default modules URI')
param psModulesUri string = 'https://devopsgallerystorage.blob.core.windows.net/packages/'

var psModules = {
  azureRmProfile: {
    name: 'AzureRm.Profile'
    url: uri(psModulesUri, 'azurerm.profile.1.0.11.nupkg')
  }
  azureRmResources: {
    name: 'AzureRm.Resources'
    url: uri(psModulesUri, 'azurerm.resources.2.0.2.nupkg')
  }
  azureStorage: {
    name: 'Azure.Storage'
    url: uri(psModulesUri, 'azure.storage.1.1.5.nupkg')
  }
  azureRmStorage: {
    name: 'AzureRm.Storage'
    url: uri(psModulesUri, 'azurerm.storage.1.1.3.nupkg')
  }
  azureRmOperationalInsights: {
    name: 'AzureRm.OperationalInsights'
    url: uri(psModulesUri, 'azurerm.operationalinsights.1.0.9.nupkg')
  }
  azureRmSiteRecovery: {
    name: 'AzureRm.SiteRecovery'
    url: uri(psModulesUri, 'azurerm.siterecovery.1.1.10.nupkg')
  }
  azureRmRecoveryServices: {
    name: 'AzureRm.RecoveryServices'
    url: uri(psModulesUri, 'azurerm.recoveryservices.1.1.3.nupkg')
  }
  azureRmBackup: {
    name: 'AzureRm.Backup'
    url: uri(psModulesUri, 'azurerm.backup.1.0.9.nupkg')
  }
  azureRmCompute: {
    name: 'AzureRm.Compute'
    url: uri(psModulesUri, 'azurerm.compute.1.3.3.nupkg')
  }
  azureRmAutomation: {
    name: 'AzureRm.Automation'
    url: uri(psModulesUri, 'azurerm.automation.1.0.11.nupkg')
  }
  omsASRMonitoring: {
    name: 'OMSIngestionAPI'
    url: 'https://github.com/krnese/AzureDeploy/raw/master/OMS/OMSIngestionAPI.zip'
  }
}
var runbooks = {
  omsASRMonitoring: {
    name: 'OMSASRMonitoring'
    version: '1.0.0.0'
    description: 'Runbook to automatically ingest Recovery Services data and events into OMS Log Analytics'
    type: 'PowerShell'
  }
}
var ingestScheduleName = 'IngestAPISchedule'
var ingestionScriptUri = uri(_artifactsLocation, 'scripts/OMSASRMonitoring.ps1${_artifactsLocationSasToken}')
var ingestInterval = '1'
var ingestFrequency = 'hour'
var azureSubscriptionId = 'AzureSubscriptionId'
var omsWorkspaceId = 'OMSWorkspaceId'
var omsWorkspaceKey = 'OMSWorkspacekey'

resource omslogAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: omsLogAnalyticsWorkspaceName
  location: location
}

resource omslogAnalyticsWorkspaceName_Microsoft_Windows_Hyper_V_VMMS_Admin 'Microsoft.OperationalInsights/workspaces/datasources@2023-09-01' = {
  parent: omslogAnalyticsWorkspace
  name: 'Microsoft-Windows-Hyper-V-VMMS-Admin'
  kind: 'WindowsEvent'
  properties: {
    eventLogName: 'Microsoft-Windows-Hyper-V-VMMS-Admin'
    eventTypes: [
      {
        eventType: 'Error'
      }
      {
        eventType: 'Warning'
      }
      {
        eventType: 'Information'
      }
    ]
  }
}

resource omslogAnalyticsWorkspaceName_Hyper_VAzureReplicationAgent1 'Microsoft.OperationalInsights/workspaces/datasources@2023-09-01' = {
  parent: omslogAnalyticsWorkspace
  name: 'Hyper-VAzureReplicationAgent1'
  kind: 'WindowsPerformanceCounter'
  properties: {
    objectName: 'Hyper-V Azure Replication Agent'
    instanceName: '*'
    intervalSeconds: 10
    counterName: 'Average Replication Size'
  }
}

resource omslogAnalyticsWorkspaceName_Hyper_VAzureReplicationAgent2 'Microsoft.OperationalInsights/workspaces/datasources@2023-09-01' = {
  parent: omslogAnalyticsWorkspace
  name: 'Hyper-VAzureReplicationAgent2'
  kind: 'WindowsPerformanceCounter'
  properties: {
    objectName: 'Hyper-V Azure Replication Agent'
    instanceName: '*'
    intervalSeconds: 10
    counterName: 'Replication Throughput'
  }
}

resource omslogAnalyticsWorkspaceName_Hyper_VAzureReplicationAgent3 'Microsoft.OperationalInsights/workspaces/datasources@2023-09-01' = {
  parent: omslogAnalyticsWorkspace
  name: 'Hyper-VAzureReplicationAgent3'
  kind: 'WindowsPerformanceCounter'
  properties: {
    objectName: 'Hyper-V Azure Replication Agent'
    instanceName: '*'
    intervalSeconds: 10
    counterName: 'Network Send Throughput'
  }
}

resource omslogAnalyticsWorkspaceName_Hyper_VAzureReplicationAgent4 'Microsoft.OperationalInsights/workspaces/datasources@2023-09-01' = {
  parent: omslogAnalyticsWorkspace
  name: 'Hyper-VAzureReplicationAgent4'
  kind: 'WindowsPerformanceCounter'
  properties: {
    objectName: 'Hyper-V Azure Replication Agent'
    instanceName: '*'
    intervalSeconds: 10
    counterName: 'Replication Count'
  }
}

resource omslogAnalyticsWorkspaceName_Hyper_VAzureReplicationAgent5 'Microsoft.OperationalInsights/workspaces/datasources@2023-09-01' = {
  parent: omslogAnalyticsWorkspace
  name: 'Hyper-VAzureReplicationAgent5'
  kind: 'WindowsPerformanceCounter'
  properties: {
    objectName: 'Hyper-V Azure Replication Agent'
    instanceName: '*'
    intervalSeconds: 10
    counterName: 'Network Bytes Sent'
  }
}

resource omslogAnalyticsWorkspaceName_Hyper_VAzureReplicationAgent6 'Microsoft.OperationalInsights/workspaces/datasources@2023-09-01' = {
  parent: omslogAnalyticsWorkspace
  name: 'Hyper-VAzureReplicationAgent6'
  kind: 'WindowsPerformanceCounter'
  properties: {
    objectName: 'Hyper-V Azure Replication Agent'
    instanceName: '*'
    intervalSeconds: 10
    counterName: 'Last Replication Size'
  }
}

resource omslogAnalyticsWorkspaceName_Hyper_VAzureReplicationAgent7 'Microsoft.OperationalInsights/workspaces/datasources@2023-09-01' = {
  parent: omslogAnalyticsWorkspace
  name: 'Hyper-VAzureReplicationAgent7'
  kind: 'WindowsPerformanceCounter'
  properties: {
    objectName: 'Hyper-V Azure Replication Agent'
    instanceName: '*'
    intervalSeconds: 10
    counterName: 'Resynchronized Bytes'
  }
}

resource omsAutomationAccount 'Microsoft.Automation/automationAccounts@2021-04-01' = {
  location: location
  name: omsAutomationAccountName
  properties: {
    sku: {
      name: 'Basic'
    }
  }
}

resource omsAutomationAccountName_omsWorkspaceId 'Microsoft.Automation/automationAccounts/variables@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${omsWorkspaceId}'
  location: location
  properties: {
    description: 'OMS Workspace Id'
    value: '"${reference(omslogAnalyticsWorkspace.id,'2020-08-01').customerId}"'
  }
}

resource omsAutomationAccountName_omsWorkspaceKey 'Microsoft.Automation/automationAccounts/variables@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${omsWorkspaceKey}'
  location: location
  properties: {
    description: 'OMS Workspace key'
    value: '"${listKeys(omslogAnalyticsWorkspace.id,'2020-08-01').primarySharedKey}"'
  }
}

resource omsAutomationAccountName_azureSubscriptionId 'Microsoft.Automation/automationAccounts/variables@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${azureSubscriptionId}'
  location: location
  properties: {
    description: 'Azure Subscription Id'
    isEncrypted: false
    type: 'string'
    value: '"${subscription().subscriptionId}"'
  }
}

resource omsAutomationAccountName_psModules_azureRmOperationalInsights_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureRmOperationalInsights.name}'
  properties: {
    contentLink: {
      uri: psModules.azureRmOperationalInsights.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureRmProfile_name
  ]
}

resource omsAutomationAccountName_psModules_azureRmResources_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureRmResources.name}'
  properties: {
    contentLink: {
      uri: psModules.azureRmResources.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureRmProfile_name
  ]
}

resource omsAutomationAccountName_psModules_azureRmAutomation_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureRmAutomation.name}'
  properties: {
    contentLink: {
      uri: psModules.azureRmAutomation.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureRmProfile_name
    omsAutomationAccountName_psModules_azureRmResources_name
  ]
}

resource omsAutomationAccountName_psModules_azureRmStorage_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureRmStorage.name}'
  properties: {
    contentLink: {
      uri: psModules.azureRmStorage.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureRmProfile_name
    omsAutomationAccountName_psModules_azureStorage_name
  ]
}

resource omsAutomationAccountName_psModules_azureStorage_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureStorage.name}'
  properties: {
    contentLink: {
      uri: psModules.azureStorage.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureRmProfile_name
  ]
}

resource omsAutomationAccountName_psModules_azureRmCompute_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureRmCompute.name}'
  properties: {
    contentLink: {
      uri: psModules.azureRmCompute.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureRmProfile_name
  ]
}

resource omsAutomationAccountName_psModules_azureRmSiteRecovery_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureRmSiteRecovery.name}'
  properties: {
    contentLink: {
      uri: psModules.azureRmSiteRecovery.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureRmProfile_name
    omsAutomationAccountName_psModules_azureStorage_name
  ]
}

resource omsAutomationAccountName_psModules_azureRmbackup_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureRmBackup.name}'
  properties: {
    contentLink: {
      uri: psModules.azureRmBackup.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureRmProfile_name
    omsAutomationAccountName_psModules_azureStorage_name
  ]
}

resource omsAutomationAccountName_psModules_azureRmRecoveryServices_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureRmRecoveryServices.name}'
  properties: {
    contentLink: {
      uri: psModules.azureRmRecoveryServices.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureRmProfile_name
    omsAutomationAccountName_psModules_azureStorage_name
  ]
}

resource omsAutomationAccountName_psModules_azureRmProfile_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.azureRmProfile.name}'
  properties: {
    contentLink: {
      uri: psModules.azureRmProfile.url
    }
  }
}

resource omsAutomationAccountName_psModules_omsASRMonitoring_name 'Microsoft.Automation/automationAccounts/Modules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${psModules.omsASRMonitoring.name}'
  properties: {
    contentLink: {
      uri: psModules.omsASRMonitoring.url
    }
  }
  dependsOn: [
    omsAutomationAccountName_psModules_azureStorage_name
  ]
}

resource omsAutomationAccountName_runbooks_omsASRMonitoring_name 'Microsoft.Automation/automationAccounts/runbooks@2020-01-13-preview' = {
  parent: omsAutomationAccount
  name: '${runbooks.omsASRMonitoring.name}'
  location: location
  properties: {
    runbookType: runbooks.omsASRMonitoring.type
    logProgress: false
    logVerbose: false
    description: runbooks.omsASRMonitoring.description
    publishContentLink: {
      uri: ingestionScriptUri
      version: runbooks.omsASRMonitoring.version
    }
  }
  dependsOn: [
    omsAutomationAccountName_azureSubscriptionId
    omsAutomationAccountName_omsWorkspaceId
    omsAutomationAccountName_omsWorkspaceKey
    omsAutomationAccountName_psModules_azureRmProfile_name
    omsAutomationAccountName_psModules_azureRmResources_name
    omsAutomationAccountName_psModules_azureRmCompute_name
    omsAutomationAccountName_psModules_azureStorage_name
    omsAutomationAccountName_psModules_azureRmStorage_name
    omsAutomationAccountName_psModules_azureRmRecoveryServices_name
    omsAutomationAccountName_psModules_azureRmSiteRecovery_name
    omsAutomationAccountName_psModules_azureRmbackup_name
    omsAutomationAccountName_psModules_azureRmOperationalInsights_name
    omsAutomationAccountName_psModules_azureRmAutomation_name
    omsAutomationAccountName_psModules_omsASRMonitoring_name
  ]
}

resource omsAutomationAccountName_ingestschedule 'microsoft.automation/automationAccounts/schedules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${ingestScheduleName}'
  location: location
  properties: {
    description: 'OMS Ingestion API Scheduler'
    isEnabled: 'true'
    interval: ingestInterval
    frequency: ingestFrequency
  }
  dependsOn: [
    omsAutomationAccountName_runbooks_omsASRMonitoring_name
  ]
}

resource omsAutomationAccountName_IngestScheduleGuid 'microsoft.automation/automationAccounts/jobSchedules@2021-04-01' = {
  parent: omsAutomationAccount
  name: '${ingestScheduleGuid}'
  location: location
  properties: {
    schedule: {
      name: ingestScheduleName
    }
    runbook: {
      name: runbooks.omsASRMonitoring.name
    }
  }
  dependsOn: [
    omsAutomationAccountName_ingestschedule
    omsAutomationAccountName_runbooks_omsASRMonitoring_name
  ]
}

output AutomationAccontName string = 'Microsoft.Automation/automationAccounts/${omsAutomationAccountName}'
output LogAnalyticsworkspacename string = 'Microsoft.OperationalInsights/workspaces/${omsLogAnalyticsWorkspaceName}'
