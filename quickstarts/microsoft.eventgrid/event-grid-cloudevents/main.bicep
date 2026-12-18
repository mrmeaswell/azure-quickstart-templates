@description('The region where resources are deployed')
param location string = resourceGroup().location

@description('Name of Logic App')
param logicAppName string = 'logicapp-${uniqueString(resourceGroup().id)}'

@description('Name of Event Grid Topic')
param eventGridTopicName string = 'eventgridtopic-${uniqueString(resourceGroup().id)}'

@description('Name of Event Grid Subscription')
param eventGridSubscriptionName string = 'eventgridsubscription-${uniqueString(resourceGroup().id)}'

var logicApp = {
  name: logicAppName
  resourceId: resourceId('Microsoft.Logic/workflows', logicAppName)
  location: location
  triggerId: resourceId('Microsoft.Logic/workflows/triggers', logicAppName, 'manual')
}
var eventGridTopic = {
  name: eventGridTopicName
  resourceId: resourceId('Microsoft.EventGrid/topics', eventGridTopicName)
  location: location
}
var eventGridSubscription = {
  name: eventGridSubscriptionName
  location: location
}
var tags = {
  projectUrl: 'https://github.com/Azure/azure-quickstart-templates'
  repositoryUrl: 'https://github.com/Azure/azure-quickstart-templates'
  license: 'https://raw.githubusercontent.com/Azure/azure-quickstart-templates/master/LICENSE'
}

resource logicApp_name 'Microsoft.Logic/workflows@2019-05-01' = {
  name: logicApp.name
  location: logicApp.location
  tags: tags
  properties: {
    state: 'Enabled'
    definition: {
      '$schema': 'https://schema.management.azure.com/providers/Microsoft.Logic/schemas/2016-06-01/workflowdefinition.json#'
      contentVersion: '1.0.0.0'
      parameters: {}
      triggers: {
        manual: {
          type: 'Request'
          kind: 'Http'
          inputs: {
            method: 'POST'
          }
        }
      }
    }
  }
}

resource eventGridTopic_name 'Microsoft.EventGrid/topics@2020-06-01' = {
  name: eventGridTopic.name
  location: eventGridTopic.location
  tags: tags
  properties: {
    inputSchema: 'CloudEventV01Schema'
  }
}

resource eventGridSubscription_name 'Microsoft.EventGrid/eventSubscriptions@2019-06-01' = {
  scope: eventGridTopic_name
  name: eventGridSubscription.name
  location: eventGridSubscription.location
  tags: tags
  properties: {
    eventDeliverySchema: 'CloudEventV01Schema'
    destination: {
      endpointType: 'WebHook'
      properties: {
        endpointUrl: listCallbackUrl(logicApp.triggerId, '2019-05-01').value
      }
    }
    filter: {
      isSubjectCaseSensitive: false
    }
  }
  dependsOn: [
    logicApp_name
  ]
}

output eventGridTopicEndpointUrl string = eventGridTopic_name.properties.endpoint
