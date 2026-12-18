@description('The name of the web app that would use this public certificate. The web app should belong to a dedicated App Service Plan.')
param exisitngWebAppName string

@description('Location where you wish to install the public certificate. \'LocalMachineMy\' is supported in App Service Environment only.')
@allowed([
  'CurrentUserMy'
  'LocalMachineMy'
])
param publicCertificateLocation string

@description('Location for all resources.')
param location string = resourceGroup().location

@description('Base 64 encoded public certificate file. \'azuredeploy.parameters.json\' file contains an example of this parameter.')
param blob string

var publicCertificateName = '${exisitngWebAppName}-publiccert'

resource exisitngWebAppName_publicCertificate 'Microsoft.Web/sites/publicCertificates@2020-10-01' = {
  name: '${exisitngWebAppName}/${publicCertificateName}'
  location: location
  properties: {
    publicCertificateLocation: publicCertificateLocation
    blob: blob
  }
}
