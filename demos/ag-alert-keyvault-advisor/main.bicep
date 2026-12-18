param alertName string

@description('Resource Group example /subscriptions/subs-id/resourceGroups/rg-name')
param applicationGatewayResourceGroup string

@description('Action Group ResourceID example /subscriptions/subs-id/resourceGroups/rg-name/providers/microsoft.insights/actiongroups/action-group-name')
param actionGroupResourceID string

resource alert 'microsoft.insights/activityLogAlerts@2020-10-01' = {
  name: alertName
  location: 'Global'
  properties: {
    scopes: [
      applicationGatewayResourceGroup
    ]
    condition: {
      allOf: [
        {
          field: 'properties.recommendationType'
          equals: '3467464b-955a-4caf-95e5-547344ba0281'
        }
        {
          field: 'category'
          equals: 'Recommendation'
        }
        {
          field: 'operationName'
          equals: 'Microsoft.Advisor/recommendations/available/action'
        }
      ]
    }
    actions: {
      actionGroups: [
        {
          actionGroupId: actionGroupResourceID
          webhookProperties: {}
        }
      ]
    }
    enabled: true
  }
}
