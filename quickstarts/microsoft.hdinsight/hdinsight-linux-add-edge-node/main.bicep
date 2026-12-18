@description('The name of the HDInsight cluster to create. This must be a unique name, less than 59 characters, can contain letters, numbers, and hyphens (the first and last characters must be a letter or number).  The name can not contain a reserved keyword.')
@maxLength(59)
param clusterName string

@description('The base URI where artifacts required by this template are located. When the template is deployed using the accompanying scripts, a private location in the subscription will be used and this value will be automatically generated.')
param _artifactsLocation string = deployment().properties.templateLink.uri

@description('The sasToken required to access _artifactsLocation.  When the template is deployed using the accompanying scripts, a sasToken will be automatically generated.')
@secure()
param _artifactsLocationSasToken string = ''

@description('A script action folder holding the script.')
param installScriptActionFolder string = 'scripts'

@description('A script action you can run on the empty node to install or configure additiona software.')
param installScriptAction string = 'EmptyNodeSetup.sh'

@description('This is the EdgeNode Azure Virtual Machine size, and will effect the cost.  If you don\'t know, just accept the default value.')
@allowed([
  'Standard_D4s_v5'
  'Standard_A8_v2'
  'Standard_E2_v3'
  'Standard_E4_v3'
  'Standard_E8_v3'
  'Standard_E16_v3'
  'Standard_E20_v3'
  'Standard_E32_v3'
  'Standard_E48_v3'
])
param EdgeNodeVirtualMachineSize string = 'Standard_E4_v3'

var applicationName = 'new-edgenode'

resource clusterName_application 'Microsoft.HDInsight/clusters/applications@2021-06-01' = {
  name: '${clusterName}/${applicationName}'
  properties: {
    marketplaceIdentifier: 'EmptyNode'
    computeProfile: {
      roles: [
        {
          name: 'edgenode'
          targetInstanceCount: 1
          hardwareProfile: {
            vmSize: EdgeNodeVirtualMachineSize
          }
        }
      ]
    }
    installScriptActions: [
      {
        name: 'emptynode-${uniqueString(applicationName)}'
        uri: uri(_artifactsLocation, '${installScriptActionFolder}/${installScriptAction}${_artifactsLocationSasToken}')
        roles: [
          'edgenode'
        ]
      }
    ]
    sshEndpoints: [
      {
        location: '${applicationName}.${clusterName}-ssh.azurehdinsight.net'
        destinationPort: 22
        publicPort: 22
      }
    ]
    applicationType: 'CustomApplication'
  }
}

output application object = clusterName_application.properties
