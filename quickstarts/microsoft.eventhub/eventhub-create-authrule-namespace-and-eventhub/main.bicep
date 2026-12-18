@description('Name of EventHub namespace')
param namespaceName string

@description('Name of Namespace Authorization Rule')
param namespaceAuthorizationRuleName string

@description('Name of Event Hub')
param eventHubName string

@description('Name of Eventhub Authorization Rule')
param eventhubAuthorizationRuleName string

@description('Name of Eventhub Authorization Rule')
param eventhubAuthorizationRuleName1 string

@description('Name of Consumer Group')
param consumerGroupName string

@description('Location for all resources.')
param location string = resourceGroup().location

resource namespace 'Microsoft.EventHub/namespaces@2024-01-01' = {
  name: namespaceName
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    isAutoInflateEnabled: true
    maximumThroughputUnits: 7
  }
}

resource namespaceName_eventHub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: namespace
  name: '${eventHubName}'
  properties: {
    messageRetentionInDays: 4
    partitionCount: 4
  }
}

resource namespaceName_eventHubName_consumerGroup 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2024-01-01' = {
  parent: namespaceName_eventHub
  name: consumerGroupName
  properties: {
    userMetadata: 'User Metadata'
  }
}

resource namespaceName_eventHubName_eventhubAuthorizationRule 'Microsoft.EventHub/namespaces/eventhubs/authorizationRules@2024-01-01' = {
  parent: namespaceName_eventHub
  name: eventhubAuthorizationRuleName
  properties: {
    rights: [
      'Send'
      'Listen'
      'Manage'
    ]
  }
}

resource namespaceName_eventHubName_eventhubAuthorizationRule1 'Microsoft.EventHub/namespaces/eventhubs/authorizationRules@2024-01-01' = {
  parent: namespaceName_eventHub
  name: eventhubAuthorizationRuleName1
  properties: {
    rights: [
      'Send'
    ]
  }
}

resource namespaceName_namespaceAuthorizationRule 'Microsoft.EventHub/namespaces/AuthorizationRules@2024-01-01' = {
  parent: namespace
  name: '${namespaceAuthorizationRuleName}'
  properties: {
    rights: [
      'Send'
      'Listen'
      'Manage'
    ]
  }
}
