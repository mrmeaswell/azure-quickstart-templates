@description('URL of a ZIP archive containing VHD images files. For example: https://provider.com/bin/support/azure-vhd.zip')
@secure()
param Source string

@description('URI of a Storage Account container with a writable SAS Token.')
@secure()
param Destination string

@description('Used to force the execution when redeploying the template with the same parameters. Default: [newGuid()]')
param forceUpdateTag string = newGuid()

@description('The location in which the resources should be deployed. Default: [resourceGroup().location]')
param location string = resourceGroup().location

var urlVHDZipArchive = Source
var uriWritableStorageAccountBlobContainerSasToken = Destination
var deploymentScriptName = 'ImportVHD-FromZipArchive-${uniqueString(Source,uniqueString(Destination))}'
var userAssignedIdentityName = 'ImportVHD-FromZipArchiveURL-worker-${uniqueString(resourceGroup().id)}'
var roleAssignmentName = guid('${userAssignedIdentityName}${resourceGroup().id}contributor')
var forceUpdateTag_var = forceUpdateTag

resource userAssignedIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: userAssignedIdentityName
  location: location
}

resource roleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: roleAssignmentName
  properties: {
    roleDefinitionId: resourceId('Microsoft.Authorization/roleDefinitions', 'b24988ac-6180-42a0-ab88-20f7382dd24c')
    principalId: reference(userAssignedIdentity.id, '2015-08-31-preview').principalId
    scope: resourceGroup().id
    principalType: 'ServicePrincipal'
  }
}

resource deploymentScript 'Microsoft.Resources/deploymentScripts@2023-08-01' = {
  name: deploymentScriptName
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${userAssignedIdentity.id}': {}
    }
  }
  kind: 'AzurePowerShell'
  properties: {
    azPowerShellVersion: '5.5'
    cleanupPreference: 'OnSuccess'
    environmentVariables: [
      {
        name: 'ResourceGroupName'
        value: resourceGroup().name
      }
      {
        name: 'Source'
        secureValue: urlVHDZipArchive
      }
      {
        name: 'Destination'
        secureValue: uriWritableStorageAccountBlobContainerSasToken
      }
    ]
    forceUpdateTag: forceUpdateTag_var
    retentionInterval: 'PT4H'
    scriptContent: '# 210602 \n  \n ##### Parameters \n  \n $urlVHDZipArchive = \${Env:Source} \n $uriWritableStorageAccountBlobContainerSasToken = \${Env:Destination} \n $ResourceGroupName = \${Env:ResourceGroupName} \n  \n ##### Validate Parameters \n  \n if (! ([System.Uri]::IsWellFormedUriString($urlVHDZipArchive,[System.UriKind]::Absolute))) { \n   Throw \'The Source URL parameter is probably not well formatted. Please check and retry.\' \n } \n  \n if (! ([System.Uri]::IsWellFormedUriString($uriWritableStorageAccountBlobContainerSasToken,[System.UriKind]::Absolute))) { \n   Throw \'The Destination URI parameter is probably not well formatted. The URI of a Storage Account Container with a SAS Token is expected. Please check and retry.\' \n } \n  \n ##### Variables \n  \n $base_path=\'/mnt/azscripts\' \n $temp_path=\'{0}/temp\' -f $base_path \n New-Item -Type Directory -ErrorAction SilentlyContinue $temp_path \n  \n $timestamp = Get-Date -Format \'yyMMddHHmmss\' \n  \n ##### Prereqs \n  \n Write-Output \'Increase file share quota to 4TB instead of 2GB before downloading and expanding\' \n $QuotaGiB = \'4096\' \n Get-AzStorageAccount -ResourceGroupName $ResourceGroupName | Where-Object { $_.StorageAccountName -like \'*azscripts\' } | ForEach-Object { \n   $StorageAccount = $_ \n   Get-AzStorageShare -Context $StorageAccount.Context | ForEach-Object {  \n     $Share = $_ \n     Set-AzStorageShareQuota -ShareName $Share.Name -Context $StorageAccount.Context -Quota $QuotaGiB \n   } \n } \n  \n ##### Fetch and process \n  \n Write-Output \'Download the ZIP archive\' \n $archive_path=\'{0}/archive-{1}.zip\' -f $temp_path,$timestamp \n # Accelerate file download (initially using Invoke-WebRequest) \n (New-Object System.Net.WebClient).DownloadFile($urlVHDZipArchive, $archive_path) \n  \n Write-Output \'Expand locally\' \n $expanded_archive_path =\'{0}/expanded-{1}\' -f $temp_path,$timestamp \n New-Item -Type Directory -ErrorAction SilentlyContinue $expanded_archive_path \n Expand-Archive -Path $archive_path -DestinationPath $expanded_archive_path -Force \n  \n ##### Upload to Azure Storage account \n  \n Write-Output \'Upload extracted VHD file(s)\' \n  \n $DeploymentScriptOutputs = @{} \n $DeploymentScriptOutputs[\'vhdBlobUriList\'] = @{} \n $DeploymentScriptOutputs[\'vhdBlobSHA256List\'] = @{} \n  \n $StorageAccountContainerUri = ($uriWritableStorageAccountBlobContainerSasToken -split [Regex]::Escape(\'?\'))[0] \n $StorageAccountName = (([System.Uri]$uriWritableStorageAccountBlobContainerSasToken).Host -split [Regex]::Escape(\'.\'))[0] \n $ContainerName = ($StorageAccountContainerUri -split \'/\')[-1]  # Last element \n $StorageAccountContainerSASToken = ($uriWritableStorageAccountBlobContainerSasToken -split [Regex]::Escape(\'?\'))[1] \n $StorageAccountContext = New-AzStorageContext -StorageAccountName $StorageAccountName -SasToken $StorageAccountContainerSASToken \n  \n $vhd_filepath=\'{0}/*.vhd\' -f  $expanded_archive_path \n  \n Get-Item $vhd_filepath | ForEach-Object { \n   $localFilePath = $_ \n   $vhdBlobName = $localFilePath.Name \n   $vhdBlobUri = \'{0}/{1}\' -f $StorageAccountContainerUri,$vhdBlobName \n  \n   $hash = (Get-FileHash -Algorithm SHA256 -Path $localFilePath).Hash \n   $metadata = @{\'SHA256\' = $hash; } \n  \n   Write-Output \'Uploading \' + $vhdBlobName \n   Set-AzStorageBlobContent -File $localFilePath -Context $StorageAccountContext -Container $ContainerName -Blob $vhdBlobName -BlobType Page -Metadata $metadata -Force \n   $DeploymentScriptOutputs[\'vhdBlobUriList\'][$vhdBlobName] = $vhdBlobUri \n   $DeploymentScriptOutputs[\'vhdBlobSHA256List\'][$vhdBlobName] = $hash \n } \n '
  }
  dependsOn: [
    roleAssignment
  ]
}

output vhdBlobUriList object = deploymentScript.properties.outputs.vhdBlobUriList
