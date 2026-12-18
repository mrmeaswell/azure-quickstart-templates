@description('Name for the Action group.')
@minLength(1)
param actionGroupName string = 'autoscaleActionGroup'

@description('Short name for the Action group.')
@minLength(1)
@maxLength(12)
param actionGroupShortName string = 'autoscaleAG'

@description('Email address.')
param emailAddress string

@description('Name for the Activity log alert.')
@minLength(1)
param activityLogAlertName string = 'autoscaleFailedAlert'

resource actionGroup 'Microsoft.Insights/actionGroups@2019-06-01' = {
  name: actionGroupName
  location: 'Global'
  properties: {
    groupShortName: actionGroupShortName
    enabled: true
    emailReceivers: [
      {
        name: 'emailReceiver'
        emailAddress: emailAddress
      }
    ]
  }
}

resource activityLogAlert 'Microsoft.Insights/activityLogAlerts@2017-04-01' = {
  name: activityLogAlertName
  location: 'Global'
  properties: {
    enabled: true
    scopes: [
      subscription().id
    ]
    condition: {
      allOf: [
        {
          field: 'Category'
          equals: 'Autoscale'
        }
        {
          field: 'Status'
          equals: 'Failed'
        }
      ]
    }
    actions: {
      actionGroups: [
        {
          actionGroupId: actionGroup.id
        }
      ]
    }
  }
}
