@description('Location for all resources')
param location string = resourceGroup().location

@description('Specify the workspace name')
param workspaceName string = ''

@description('Select the SKU for your workspace')
@allowed([
  'free'
  'pernode'
  'standard'
])
param workspaceSku string = 'standard'

var omsSolutions = {
  customSolution: {
    name: 'AzureAutomationJobMonitoring'
    solutionName: 'AzureAutomationJobMonitoring[${workspaceName}]'
    publisher: 'cameron.fuller@catapultsystems.com'
    displayName: 'Azure Automation Job Monitoring'
    description: 'Monitor automation runbook jobs'
    author: 'cameron.fuller@catapultsystems.com'
  }
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaceName
  location: location
  properties: {
    sku: {
      name: workspaceSku
    }
  }
}

resource workspaceName_omsSolutions_customSolution_name 'Microsoft.OperationalInsights/workspaces/views@2023-09-01' = {
  parent: workspace
  name: '${omsSolutions.customSolution.name}'
  location: location
  properties: {
    Name: 'Azure Automation Job Monitoring'
    Author: 'cameron.fuller@catapultsystems.com'
    Source: 'Local'
    Dashboard: [
      {
        Type: 'Blade'
        Version: 0
        Configuration: {
          General: {
            title: 'Recent Azure Automation Jobs'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Jobs run'
          }
          Donut: {
            Query: 'Category=JobLogs  | measure count() by RunbookName_s'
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
            Query: 'Category=JobLogs  | measure count() by RunbookName_s'
            HideGraph: false
            enableSparklines: true
            operation: 'Summary'
            ColumnsTitle: {
              Name: 'Name'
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
            title: 'Recent Azure Automation Jobs'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Jobs run'
          }
          LineChart: {
            Query: 'Category=JobLogs NOT(ResultType="started") | measure Count() by RunbookName_s | display linechart'
            yAxis: {
              isLogarithmic: false
            }
          }
          List: {
            Query: 'Category=JobLogs NOT(ResultType="started") | measure Count() by RunbookName_s'
            HideGraph: false
            enableSparklines: true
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
            title: 'Recent Azure Automation Job'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Result'
          }
          Donut: {
            Query: 'Category=JobLogs  | measure count() by ResultType'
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
            Query: 'Category=JobLogs  | measure count() by ResultType'
            HideGraph: false
            enableSparklines: false
            operation: 'Summary'
            ColumnsTitle: {
              Name: 'Results'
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
            title: 'Recent Azure Automation Job Streams'
            newGroup: false
            useIcon: false
          }
          Header: {
            Title: 'Job Streams'
          }
          Donut: {
            Query: 'Category=JobStreams | measure count() by RunbookName_s'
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
            Query: 'Category=JobStreams | measure count() by RunbookName_s'
            HideGraph: false
            enableSparklines: false
            operation: 'Summary'
            ColumnsTitle: {
              Name: 'Computer'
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
    ]
    OverviewTile: {
      Type: 'OverviewTile'
      Version: 0
      Configuration: {
        Donut: {
          Query: 'Category=JobLogs  | measure count() by RunbookName_s'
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
