@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

@description('Naming prefix applied to the deployed VM resources')
param vmPrefix string

@description('Number of VMs')
@minValue(1)
@maxValue(10)
param numberOfInstances int

@description('Release number for the GlassFish package to be deployed')
@minValue(3)
@maxValue(4)
@allowed([
  3
  4
])
param glassfishVersion int

@description('Version of GlassFish to deploy')
@allowed([
  '3.1.1'
  '3.1.2'
  '3.1.2.2'
  '3.2'
  '4.0'
  '4.1'
])
param glassfishRelease string

@description('GlassFish admin user password')
@secure()
param glassfishAdminPassword string

@description('Location for all resources.')
param location string = resourceGroup().location

var location_var = location
var deploymentScriptFolder = 'scripts/'
var deploymentScriptFileName = 'deployGlassFish.sh'
var deploymentScriptUrl = uri(
  _artifactsLocation,
  concat(deploymentScriptFolder, deploymentScriptFileName, _artifactsLocationSasToken)
)

resource vmPrefix_deployGlassFish 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = [
  for i in range(0, numberOfInstances): {
    name: '${vmPrefix}${i}/deployGlassFish'
    location: location_var
    tags: {
      displayName: 'deployGlassFish'
    }
    properties: {
      publisher: 'Microsoft.Azure.Extensions'
      type: 'CustomScript'
      typeHandlerVersion: '2.0'
      autoUpgradeMinorVersion: true
      settings: {
        fileUris: [
          deploymentScriptUrl
        ]
      }
      protectedSettings: {
        commandToExecute: 'sudo bash ${deploymentScriptFileName} ${glassfishVersion} ${glassfishRelease} ${glassfishAdminPassword}'
      }
    }
  }
]
