@description('Name of Event Hub namespace')
param eventHubNamespaceNamePrimary string

@description('Name of Event Hub namespace')
param eventHubNamespaceNameSecondary string

@description('Name of Geo-Recovery Configuration Alias')
param aliasName string

@description('The messaging tier for Event Hub namespace')
@allowed([
  'Basic'
  'Standard'
])
param eventhubSku string = 'Standard'

@description('MessagingUnits for namespace')
@allowed([
  1
  2
  4
])
param skuCapacity int = 1

@description('Location of Primary namespace')
param locationPrimaryNamepsace string

@description('Location of Secondary namespace')
param locationSecondaryNamepsace string

resource eventHubNamespaceNameSecondary_resource 'Microsoft.EventHub/namespaces@2024-01-01' = {
  name: eventHubNamespaceNameSecondary
  location: locationSecondaryNamepsace
  sku: {
    name: eventhubSku
    tier: eventhubSku
    capacity: skuCapacity
  }
  tags: {
    tag1: 'value1'
    tag2: 'value2'
  }
}

resource eventHubNamespaceNamePrimary_resource 'Microsoft.EventHub/namespaces@2024-01-01' = {
  name: eventHubNamespaceNamePrimary
  location: locationPrimaryNamepsace
  sku: {
    name: eventhubSku
    tier: eventhubSku
    capacity: skuCapacity
  }
  tags: {
    tag1: 'value1'
    tag2: 'value2'
  }
  dependsOn: [
    eventHubNamespaceNameSecondary_resource
  ]
}

resource eventHubNamespaceNamePrimary_alias 'Microsoft.EventHub/namespaces/disasterRecoveryConfigs@2024-01-01' = {
  parent: eventHubNamespaceNamePrimary_resource
  name: '${aliasName}'
  properties: {
    partnerNamespace: eventHubNamespaceNameSecondary_resource.id
  }
}
