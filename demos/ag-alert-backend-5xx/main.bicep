param alertName string

@description('Application Gateway ResourceID example /subscriptions/subs-id/resourceGroups/rg-name/providers/Microsoft.Network/applicationGateways/agw-name')
param applicationGatewayResourceID string

@description('Action Group ResourceID example /subscriptions/subs-id/resourceGroups/rg-name/providers/microsoft.insights/actiongroups/action-group-name')
param actionGroupResourceID string

resource alert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: alertName
  location: 'global'
  properties: {
    severity: 2
    enabled: true
    scopes: [
      applicationGatewayResourceID
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    criteria: {
      allOf: [
        {
          alertSensitivity: 'High'
          failingPeriods: {
            numberOfEvaluationPeriods: 4
            minFailingPeriodsToAlert: 4
          }
          name: 'Metric1'
          metricNamespace: 'Microsoft.Network/applicationGateways'
          metricName: 'BackendResponseStatus'
          dimensions: [
            {
              name: 'HttpStatusGroup'
              operator: 'Include'
              values: [
                '5xx'
              ]
            }
          ]
          operator: 'GreaterThan'
          timeAggregation: 'Total'
          criterionType: 'DynamicThresholdCriterion'
        }
      ]
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
    }
    autoMitigate: true
    targetResourceType: 'Microsoft.Network/applicationGateways'
    actions: [
      {
        actionGroupId: actionGroupResourceID
        webHookProperties: {}
      }
    ]
  }
}
