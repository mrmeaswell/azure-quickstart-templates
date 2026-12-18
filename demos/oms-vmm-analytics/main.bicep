@description('Specify the name of the OMS workspace')
param workspaceName string

@description('Specify the region for all resources')
param location string = resourceGroup().location

@description('Specify the pricing tier')
param pricingTier string = 'Free'

@description('Specify the name of the Azure Automation account')
param automationName string

@description('Specify the comma seperated list of the on-prem VMM server(s)')
param vmmServers string

var omsSolutions = {
  customSolution: {
    name: 'VMM Analytics'
    solutionName: 'VMMAnalytics[${workspaceName}]'
    publisher: 'veharshv@microsoft.com'
    displayName: 'VMM Analytics'
    description: 'Monitor and analyze your VMM jobs'
    author: 'veharshv@microsoft.com'
  }
}
var omsWorkspaceId = 'workspaceId'
var omsWorkspaceKey = 'workspaceKey'
var vmmServersVariable = 'vmmServers'
var lastRunTimeVariable = 'lastRunTime'
var runbooks = {
  vmmAnalytics: {
    name: 'vmmanalytics'
    version: '1.0.0.0'
    description: 'Runbook to automatically ingest VMM Job data and events into OMS Log Analytics'
    type: 'PowerShell'
    uri: 'https://raw.githubusercontent.com/krnese/AzureDeploy/master/OMS/MSOMS/Solutions/vmm/scripts/vmmanalytics.ps1'
  }
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaceName
  location: location
  properties: {
    sku: {
      name: pricingTier
    }
  }
}

resource workspaceName_omsSolutions_customSolution_name 'Microsoft.OperationalInsights/workspaces/views@2023-09-01' = {
  parent: workspace
  name: '${omsSolutions.customSolution.name}'
  location: location
  properties: {
    Name: omsSolutions.customSolution.name
    DisplayName: omsSolutions.customSolution.displayName
    Description: omsSolutions.customSolution.description
    Author: omsSolutions.customSolution.author
    Source: 'Local'
    Dashboard: [
      {
        Type: 'Blade'
        Version: 0
        Configuration: {
          General: {
            title: 'Error Distribution by VMM Server'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Errors'
          }
          Donut: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!="Success (0)" | measure count() by VMMServer_s'
            CenterLegend: {
              Text: 'Total'
              Operation: 'Sum'
            }
            Options: {
              colors: [
                '#00188f'
                '#0072c6'
                '#00bcf2'
              ]
            }
          }
          List: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!="Success (0)" |measure count() by VMMServer_s'
            HideGraph: false
            enableSparklines: true
            operation: 'Summary'
            ColumnsTitle: {
              Name: 'VMM Server'
              Value: 'Count'
            }
            Color: '#0072c6'
            thresholds: {
              isEnabled: false
              values: [
                {
                  name: 'Normal'
                  threshold: 'Default'
                  color: '#009e49'
                  isDefault: true
                }
                {
                  name: 'Warning'
                  threshold: '60'
                  color: '#fcd116'
                  isDefault: false
                }
                {
                  name: 'Error'
                  threshold: '90'
                  color: '#ba141a'
                  isDefault: false
                }
              ]
            }
            NavigationQuery: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)" {selected item}'
          }
        }
      }
      {
        Type: 'Blade'
        Version: 0
        Configuration: {
          General: {
            title: 'Errors over time'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Errors over time'
          }
          LineChart: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)"  | measure count() by ErrorInfo_s| display linechart '
            Callout: {
              Title: 'Avg per 30'
              Operation: 'Average'
            }
            yAxis: {
              isLogarithmic: false
            }
          }
          List: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)"  | measure count() by ErrorInfo_s'
            HideGraph: false
            enableSparklines: false
            operation: 'Summary'
            ColumnsTitle: {
              Name: 'Type'
              Value: 'Count'
            }
            Color: '#0072c6'
            thresholds: {
              isEnabled: false
              values: [
                {
                  name: 'Normal'
                  threshold: 'Default'
                  color: '#009e49'
                  isDefault: true
                }
                {
                  name: 'Warning'
                  threshold: '60'
                  color: '#fcd116'
                  isDefault: false
                }
                {
                  name: 'Error'
                  threshold: '90'
                  color: '#ba141a'
                  isDefault: false
                }
              ]
            }
            NavigationQuery: '{selected item}'
          }
        }
      }
      {
        Type: 'Blade'
        Version: 0
        Configuration: {
          General: {
            title: 'Data type distribution'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Data types over time'
          }
          LineChart: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)" |measure count() by TimeGenerated, ErrorInfo_s, VMMServer_s interval 15minutes | display linechart'
            yAxis: {
              isLogarithmic: false
            }
          }
          List: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)" |measure count() by TimeGenerated, ErrorInfo_s, VMMServer_s interval 15minutes | display linechart'
            HideGraph: false
            enableSparklines: false
            operation: 'Summary'
            ColumnsTitle: {
              Name: 'Type'
              Value: 'Count'
            }
            Color: '#0072c6'
            thresholds: {
              isEnabled: false
              values: [
                {
                  name: 'Normal'
                  threshold: 'Default'
                  color: '#009e49'
                  isDefault: true
                }
                {
                  name: 'Warning'
                  threshold: '60'
                  color: '#fcd116'
                  isDefault: false
                }
                {
                  name: 'Error'
                  threshold: '90'
                  color: '#ba141a'
                  isDefault: false
                }
              ]
            }
            NavigationQuery: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)" {selected item}'
          }
        }
      }
      {
        Type: 'Blade'
        Version: 0
        Configuration: {
          General: {
            title: 'VMM Failed Jobs'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Failed Jobs'
          }
          Donut: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)" | measure count() by JobName_s'
            CenterLegend: {
              Text: 'Total'
              Operation: 'Sum'
            }
            Options: {
              colors: [
                '#00188f'
                '#0072c6'
                '#00bcf2'
              ]
            }
          }
          List: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)" | measure count() by JobName_s'
            HideGraph: false
            enableSparklines: false
            operation: 'Summary'
            ColumnsTitle: {
              Name: 'Jobs'
              Value: 'Failed'
            }
            Color: '#0072c6'
            thresholds: {
              isEnabled: false
              values: [
                {
                  name: 'Normal'
                  threshold: 'Default'
                  color: '#009e49'
                  isDefault: true
                }
                {
                  name: 'Warning'
                  threshold: '60'
                  color: '#fcd116'
                  isDefault: false
                }
                {
                  name: 'Error'
                  threshold: '90'
                  color: '#ba141a'
                  isDefault: false
                }
              ]
            }
            NavigationQuery: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)" {selected item}'
          }
        }
      }
      {
        Type: 'Blade'
        Version: 0
        Configuration: {
          General: {
            title: 'Distribution by Errors'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Total Errors'
          }
          Donut: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)" | measure count() by ErrorInfo_s'
            CenterLegend: {
              Text: 'Total'
              Operation: 'Sum'
            }
            Options: {
              colors: [
                '#00188f'
                '#0072c6'
                '#00bcf2'
              ]
            }
          }
          List: {
            Query: 'Type=VMMjobs_CL ErrorInfo_s!= "Success (0)" | measure count() by ErrorInfo_s'
            HideGraph: false
            enableSparklines: true
            operation: 'Summary'
            ColumnsTitle: {
              Name: 'Errors'
              Value: 'Count'
            }
            Color: '#0072c6'
            thresholds: {
              isEnabled: false
              values: [
                {
                  name: 'Normal'
                  threshold: 'Default'
                  color: '#009e49'
                  isDefault: true
                }
                {
                  name: 'Warning'
                  threshold: '60'
                  color: '#fcd116'
                  isDefault: false
                }
                {
                  name: 'Error'
                  threshold: '90'
                  color: '#ba141a'
                  isDefault: false
                }
              ]
            }
            NavigationQuery: 'Type=VMMjobs_CL {selected item}'
          }
        }
      }
      {
        Type: 'Blade'
        Version: 0
        Configuration: {
          General: {
            title: 'VMM Insights - Jobs'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Total Jobs'
          }
          Donut: {
            Query: 'Type:VMMjobs_CL | measure Count() by JobName_s'
            CenterLegend: {
              Text: 'Jobs'
              Operation: 'Sum'
            }
            Options: {
              colors: [
                '#00188f'
                '#0072c6'
                '#00bcf2'
              ]
            }
          }
          List: {
            Query: 'Type=VMMjobs_CL | measure Count() by JobName_s'
            HideGraph: false
            enableSparklines: false
            operation: 'Summary'
            ColumnsTitle: {
              Name: 'Jobs'
              Value: 'Count'
            }
            Color: '#0072c6'
            thresholds: {
              isEnabled: false
              values: [
                {
                  name: 'Normal'
                  threshold: 'Default'
                  color: '#009e49'
                  isDefault: true
                }
                {
                  name: 'Warning'
                  threshold: '60'
                  color: '#fcd116'
                  isDefault: false
                }
                {
                  name: 'Error'
                  threshold: '90'
                  color: '#ba141a'
                  isDefault: false
                }
              ]
            }
            NavigationQuery: '{selected item}'
          }
        }
      }
      {
        Type: 'Blade'
        Version: 0
        Configuration: {
          General: {
            title: 'List of queries'
            newGroup: false
            preselectedFilters: 'Type, Computer'
            renderMode: 'default'
          }
          queries: [
            {
              query: 'Type=VMMjobs_CL | measure count(), percentile25(Duration_d) as Perc25, percentile50(Duration_d) as Perc50,  percentile75(Duration_d) as Perc75, percentile90(Duration_d) as Perc90 by JobName_s'
              displayName: 'Performance analysis (All runs)'
            }
            {
              query: 'Type=VMMjobs_CL AND ErrorInfo_s= "Success (0)" | measure count(), percentile25(Duration_d) as Perc25, percentile50(Duration_d) as Perc50,  percentile75(Duration_d) as Perc75, percentile90(Duration_d) as Perc90 by JobName_s'
              displayName: 'Performance analysis (Successful runs)'
            }
            {
              query: 'Type=VMMjobs_CL | measure count() by VMMServer_s, JobName_s, Status_s | sort VMMServer_s, JobName_s, Status_s'
              displayName: 'Job failure analysis for each job type and host'
            }
          ]
        }
      }
    ]
    OverviewTile: {
      Type: 'OverviewTile'
      Version: 0
      Configuration: {
        Donut: {
          Query: 'Type=VMMjobs_CL  | measure count() by Type'
          CenterLegend: {
            Text: 'Total'
            Operation: 'Sum'
          }
          Options: {
            colors: [
              '#00188f'
              '#0072c6'
              '#00bcf2'
            ]
          }
        }
        Advanced: {
          DataFlowVerification: {
            Enabled: false
            Query: '*'
          }
        }
      }
    }
  }
}

resource omsSolutions_customSolution_solution 'Microsoft.OperationsManagement/solutions@2015-11-01-preview' = {
  name: omsSolutions.customSolution.solutionName
  location: location
  plan: {
    name: omsSolutions.customSolution.solutionName
    product: omsSolutions.customSolution.name
    publisher: omsSolutions.customSolution.publisher
    promotionCode: ''
  }
  properties: {
    workspaceResourceId: workspace.id
    containedResources: [
      workspaceName_omsSolutions_customSolution_name.id
    ]
  }
}

resource automation 'Microsoft.Automation/automationAccounts@2015-10-31' = {
  name: automationName
  location: location
  properties: {
    sku: {
      name: 'Basic'
    }
  }
  dependsOn: [
    workspace
  ]
}

resource automationName_omsWorkspaceId 'Microsoft.Automation/automationAccounts/variables@2015-10-31' = {
  parent: automation
  name: '${omsWorkspaceId}'
  location: location
  properties: {
    description: 'OMS Workspace Id'
    value: '"${reference(workspace.id,'2021-06-01').customerId}"'
  }
}

resource automationName_lastRunTimeVariable 'Microsoft.Automation/automationAccounts/variables@2021-04-01' = {
  parent: automation
  name: '${lastRunTimeVariable}'
  location: location
  properties: {
    description: 'LastRunTime variable'
  }
}

resource automationName_vmmServersVariable 'Microsoft.Automation/automationAccounts/variables@2021-04-01' = {
  parent: automation
  name: '${vmmServersVariable}'
  location: location
  properties: {
    description: 'VMMServers'
    value: '"${vmmServers}"'
  }
}

resource automationName_omsWorkspaceKey 'Microsoft.Automation/automationAccounts/variables@2021-04-01' = {
  parent: automation
  name: '${omsWorkspaceKey}'
  location: location
  properties: {
    description: 'OMS Workspace key'
    value: '"${listKeys(workspace.id,'2021-06-01').primarySharedKey}"'
  }
}

resource automationName_runbooks_vmmAnalytics_name 'Microsoft.Automation/automationAccounts/runbooks@2020-01-13-preview' = {
  parent: automation
  name: '${runbooks.vmmAnalytics.name}'
  location: location
  properties: {
    runbookType: runbooks.vmmAnalytics.type
    logProgress: false
    logVerbose: false
    description: runbooks.vmmAnalytics.description
    publishContentLink: {
      uri: runbooks.vmmAnalytics.uri
      version: runbooks.vmmAnalytics.version
    }
  }
  dependsOn: [
    automationName_omsWorkspaceId
    automationName_omsWorkspaceKey
  ]
}
