@description('Location for all resources.')
param location string = resourceGroup().location

resource availabilitySet1 'Microsoft.Compute/availabilitySets@2024-03-01' = {
  name: 'availabilitySet1'
  location: location
  properties: {
    platformFaultDomainCount: 3
    platformUpdateDomainCount: 20
  }
}
