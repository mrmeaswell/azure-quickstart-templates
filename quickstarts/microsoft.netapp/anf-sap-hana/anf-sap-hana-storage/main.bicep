@description('SAP system ID (Three characters long alpha-numeric string).')
@minLength(3)
@maxLength(3)
param SAPSystemID string

@description('Availability Zone. This is None when proximity placement group is selected.')
@allowed([
  'None'
  '1'
  '2'
  '3'
])
param AvailabilityZone string

@description('Name of proximity placement group.')
@minLength(0)
@maxLength(80)
param ProximityPlacementGroupName string = ''

@description('Resource group name for the proximity placement group')
@minLength(0)
@maxLength(90)
param ProximityPlacementGroupResourceGroup string = ''

@description('Basic or Standard network features available to the volume')
@allowed([
  'Basic'
  'Standard'
])
param NetworkFeatures string = 'Basic'

@description('SAP HANA memory (in GiB max supported 12000 GiB), used to auto compute storage size and throughput.')
@minValue(1)
@maxValue(12000)
param SAPMemoryInGibibytes int

@description('Additional memory to store snapshots, must be specified as % of RAM (range 0-200). This is used to auto compute storage size.')
@minValue(0)
@maxValue(200)
param AdditionalCapacityForSnapshotsPercentageOfRAM int = 50

@description('Starting SAP HANA Host ID. Host ID 1 indicates Master Host. Shared, Data Backup and Log Backup volumes are only provisioned for Master Host.')
@minValue(1)
@maxValue(99999)
param StartingSAPHostID int = 1

@description('Total Number of SAP HANA hosts in this deployment (currently max 5 nodes can be configured).')
@minValue(1)
@maxValue(5)
param NumberOfSAPHosts int = 1

@description('Type of role for the storage account. Primary indicates first of a SAP HANA Replication (HSR) setup or No HSR. High Availability (HA) specifies volumes for the secondary host using HSR.')
@allowed([
  'PRIMARY'
  'HA'
])
param SystemRole string = 'PRIMARY'

@description('All volume names will be prefixed with the given text. The default values for prefix text depends on system role. For PRIMARY it will be "" and for HA it will be "HA-".')
@minLength(1)
@maxLength(1024)
param Prefix string = 'default'

@description('If a Tag Key is specified, it will be added to each volume created by this ARM template. It is recommended to add a tag for HSR deployments, with the tag name as "HSRPartnerStorageResourceId".')
@maxLength(512)
param TagKey string = ''

@description('If a Tag Value is specified, it will be added to each volume created by this ARM template. The value will only be added if Tag Key was specified. It is recommended to add a tag for HSR deployments, with Tag Value as "Please enter the peering partner Volume ID" and later update it for each volume from the ANF UI.')
@maxLength(256)
param TagValue string = ''

@description('Azure NetApp Files (ANF) Location. If the resource group location is different than ANF location, ANF location needs to be specified.')
@minLength(1)
@maxLength(1024)
param AzureNetappFilesLocation string = resourceGroup().location

@description('Name of Azure NetApp Files (ANF) account.')
@minLength(1)
@maxLength(128)
param ANFNetappAccount string

@description('Name of Capacity Pool in Azure NetApp Files (ANF) account. All the volumes are created using this capacity pool.')
@minLength(1)
@maxLength(64)
param CapacityPool string

@description('Virtual Network name for the subnet.')
@minLength(1)
@maxLength(1024)
param VirtualNetwork string

@description('Delegated Subnet name.')
@minLength(1)
@maxLength(1024)
param DelegatedSubnet string = 'default'

@description('Specify capacity (in GiB). Possible values can be "auto" or integer values (min 100 GiB) representing size.')
@minLength(1)
@maxLength(16)
param DataSizeInGibibytes string = 'auto'

@description('Specify throughput in MiB/s. Possible values can be "auto" or integer values (min 1 MiB/s) representing throughput.')
@minLength(1)
@maxLength(16)
param DataPerformanceInMebibytesPerSecond string = 'auto'

@description('Specify capacity (in GiB). Possible values can be "auto" or integer values (min 100 GiB) representing size.')
@minLength(1)
@maxLength(16)
param LogSizeInGibibytes string = 'auto'

@description('Define throughput in MiB/s. Possible values can be "auto" or integer values (min 1 MiB/s) representing throughput.')
@minLength(1)
@maxLength(16)
param LogPerformanceInMebibytesPerSecond string = 'auto'

@description('Specify capacity (in GiB). Possible values can be "auto", none or integer values (min 100 GiB) representing size. The values are only considered if SAP HANA Host ID is 1, in other cases shared storage is not deployed.')
@minLength(1)
@maxLength(16)
param SharedSizeInGibibytes string = 'auto'

@description('Specify throughput in MiB/s. Possible values can be "auto" or integer values (min 1 MiB/s) representing throughput.')
@minLength(1)
@maxLength(16)
param SharedPerformanceInMebibytesPerSecond string = 'auto'

@description('NFS Protocol version for data backup and log backup volumes. This option is common for the two volumes.')
@allowed([
  'NFSv3'
  'NFSv4.1'
])
param DataBackupAndLogBackupNFSVersion string = 'NFSv4.1'

@description('Specify capacity (in GiB). Possible values can be "auto", none or integer values (min 100 GiB) representing size. The values are only considered if SAP HANA Host ID is 1, in other cases data backup storage is not deployed.')
@minLength(1)
@maxLength(16)
param DataBackupSizeInGibibytes string = 'auto'

@description('Specify throughput in MiB/s. Possible values can be "auto" or integer values (min 1 MiB/s) representing throughput.')
@minLength(1)
@maxLength(16)
param DataBackupPerformanceInMebibytesPerSecond string = 'auto'

@description('Specify capacity (in GiB). Possible values can be "auto", none or integer values (min 100 GiB) representing size. The values are only considered if SAP HANA Host ID is 1, in other cases log backup storage is not deployed.')
@minLength(1)
@maxLength(16)
param LogBackupSizeInGibibytes string = 'auto'

@description('Specify throughput in MiB/s. Possible values can be "auto" or integer values (min 1 MiB/s) representing throughput.')
@minLength(1)
@maxLength(16)
param LogBackupPerformanceInMebibytesPerSecond string = 'auto'

var location = AzureNetappFilesLocation
var SAPApplicationType = 'SAP-HANA'
var paddedLength = 5
var mappingSystemRole = {
  PRIMARY: {
    defaultPrefix: ''
  }
  HA: {
    defaultPrefix: 'HA-'
  }
}
var _1GiBInBytes = (1024 * (1024 * 1024))
var _1TiBInGiB = 1024
var volumeRolePrefix = ((Prefix == 'default') ? mappingSystemRole[SystemRole].defaultPrefix : '${Prefix}-')
var volumeGroupPrefix = '${ANFNetappAccount}/SAP-HANA-${volumeRolePrefix}${SAPSystemID}-'
var totalWorkerHosts = ((StartingSAPHostID == 1) ? (NumberOfSAPHosts - 1) : NumberOfSAPHosts)
var tagPayload = {
  '${TagKey}': TagValue
}
var emptyTag = {}
var volumeTag = ((TagKey == '') ? emptyTag : tagPayload)
var zones = (empty(ProximityPlacementGroupName)
  ? ((AvailabilityZone == 'None') ? [] : array(AvailabilityZone))
  : json('null'))
var proximityPlacementGroup = (empty(ProximityPlacementGroupName)
  ? json('null')
  : resourceId(
      ProximityPlacementGroupResourceGroup,
      'Microsoft.Compute/proximityPlacementGroups',
      ProximityPlacementGroupName
    ))
var autoDataVolumeSize = max(
  100,
  (SAPMemoryInGibibytes + int(((AdditionalCapacityForSnapshotsPercentageOfRAM * SAPMemoryInGibibytes) / 100)))
)
var autoDataThroughput = ((SAPMemoryInGibibytes <= (1 * _1TiBInGiB))
  ? 400
  : ((SAPMemoryInGibibytes <= (2 * _1TiBInGiB))
      ? 600
      : ((SAPMemoryInGibibytes <= (4 * _1TiBInGiB))
          ? 800
          : ((SAPMemoryInGibibytes <= (6 * _1TiBInGiB))
              ? 1000
              : ((SAPMemoryInGibibytes <= (8 * _1TiBInGiB))
                  ? 1200
                  : ((SAPMemoryInGibibytes <= (10 * _1TiBInGiB)) ? 1400 : 1500))))))
var dataVolumeSize = ((DataSizeInGibibytes == 'auto') ? autoDataVolumeSize : int(DataSizeInGibibytes))
var dataVolumeThroughput = ((DataPerformanceInMebibytesPerSecond == 'auto')
  ? autoDataThroughput
  : int(DataPerformanceInMebibytesPerSecond))
var dataVolumeNamePrefix = '${volumeRolePrefix}${SAPSystemID}-data-mnt'
var autoLogVolumeSize = max(100, int(((5 * SAPMemoryInGibibytes) / 100)))
var autoLogThroughput = ((SAPMemoryInGibibytes <= (4 * _1TiBInGiB)) ? 250 : 500)
var logVolumeSize = ((LogSizeInGibibytes == 'auto') ? autoLogVolumeSize : int(LogSizeInGibibytes))
var logVolumeThroughput = ((LogPerformanceInMebibytesPerSecond == 'auto')
  ? autoLogThroughput
  : int(LogPerformanceInMebibytesPerSecond))
var logVolumeNamePrefix = '${volumeRolePrefix}${SAPSystemID}-log-mnt'
var autoSharedVolumeSize = max(_1TiBInGiB, int((((NumberOfSAPHosts + 3) / 4) * SAPMemoryInGibibytes)))
var autoSharedThroughput = 64
var sharedVolumeSize = ((SharedSizeInGibibytes == 'auto')
  ? autoSharedVolumeSize
  : ((SharedSizeInGibibytes == 'none') ? 0 : int(SharedSizeInGibibytes)))
var sharedVolumeThroughput = ((SharedPerformanceInMebibytesPerSecond == 'auto')
  ? autoSharedThroughput
  : int(SharedPerformanceInMebibytesPerSecond))
var sharedVolumeNamePrefix = '${volumeRolePrefix}${SAPSystemID}-shared'
var autoDataBackupVolumeSize = max(100, (logVolumeSize + dataVolumeSize))
var autoDataBackupThroughput = 128
var dataBackupVolumeSize = ((DataBackupSizeInGibibytes == 'auto')
  ? autoDataBackupVolumeSize
  : ((DataBackupSizeInGibibytes == 'none') ? 0 : int(DataBackupSizeInGibibytes)))
var dataBackupVolumeThroughput = ((DataBackupPerformanceInMebibytesPerSecond == 'auto')
  ? autoDataBackupThroughput
  : int(DataBackupPerformanceInMebibytesPerSecond))
var dataBackupVolumeNamePrefix = '${volumeRolePrefix}${SAPSystemID}-data-backup'
var autoLogBackupVolumeSize = 512
var autoLogBackupThroughput = 250
var logBackupVolumeSize = ((LogBackupSizeInGibibytes == 'auto')
  ? autoLogBackupVolumeSize
  : ((LogBackupSizeInGibibytes == 'none') ? 0 : int(LogBackupSizeInGibibytes)))
var logBackupVolumeThroughput = ((LogBackupPerformanceInMebibytesPerSecond == 'auto')
  ? autoLogBackupThroughput
  : int(LogBackupPerformanceInMebibytesPerSecond))
var logBackupVolumeNamePrefix = '${volumeRolePrefix}${SAPSystemID}-log-backup'
var isNFSv3Enabled = ((DataBackupAndLogBackupNFSVersion == 'NFSv3') ? 'true' : 'false')
var isNFSv41Enabled = ((DataBackupAndLogBackupNFSVersion == 'NFSv4.1') ? 'true' : 'false')
var dataVolumePayload = {
  name: concat(dataVolumeNamePrefix, padLeft(1, paddedLength, '0'))
  tags: volumeTag
  zones: zones
  properties: {
    creationToken: concat(dataVolumeNamePrefix, padLeft(1, paddedLength, '0'))
    networkFeatures: NetworkFeatures
    proximityPlacementGroup: proximityPlacementGroup
    usageThreshold: (_1GiBInBytes * dataVolumeSize)
    capacityPoolResourceId: resourceId('Microsoft.NetApp/netAppAccounts/capacityPools', ANFNetappAccount, CapacityPool)
    kerberosEnabled: false
    volumeSpecName: 'data'
    throughputMibps: dataVolumeThroughput
    subnetId: resourceId('Microsoft.Network/virtualNetworks/subnets', VirtualNetwork, DelegatedSubnet)
    exportPolicy: {
      rules: [
        {
          ruleIndex: 1
          unixReadOnly: false
          unixReadWrite: true
          cifs: false
          nfsv3: false
          nfsv41: true
          allowedClients: '0.0.0.0/0'
          kerberos5ReadOnly: false
          kerberos5ReadWrite: false
          kerberos5iReadOnly: false
          kerberos5iReadWrite: false
          kerberos5pReadOnly: false
          kerberos5pReadWrite: false
          hasRootAccess: true
        }
      ]
    }
    protocolTypes: [
      'NFSv4.1'
    ]
  }
}
var logVolumePayload = {
  name: concat(logVolumeNamePrefix, padLeft(1, paddedLength, '0'))
  tags: volumeTag
  zones: zones
  properties: {
    creationToken: concat(logVolumeNamePrefix, padLeft(1, paddedLength, '0'))
    networkFeatures: NetworkFeatures
    proximityPlacementGroup: proximityPlacementGroup
    usageThreshold: (_1GiBInBytes * logVolumeSize)
    capacityPoolResourceId: resourceId('Microsoft.NetApp/netAppAccounts/capacityPools', ANFNetappAccount, CapacityPool)
    kerberosEnabled: false
    volumeSpecName: 'log'
    throughputMibps: logVolumeThroughput
    subnetId: resourceId('Microsoft.Network/virtualNetworks/subnets', VirtualNetwork, DelegatedSubnet)
    exportPolicy: {
      rules: [
        {
          ruleIndex: 1
          unixReadOnly: false
          unixReadWrite: true
          cifs: false
          nfsv3: false
          nfsv41: true
          allowedClients: '0.0.0.0/0'
          kerberos5ReadOnly: false
          kerberos5ReadWrite: false
          kerberos5iReadOnly: false
          kerberos5iReadWrite: false
          kerberos5pReadOnly: false
          kerberos5pReadWrite: false
          hasRootAccess: true
        }
      ]
    }
    protocolTypes: [
      'NFSv4.1'
    ]
  }
}
var sharedVolumePayload = {
  name: sharedVolumeNamePrefix
  tags: volumeTag
  zones: zones
  properties: {
    creationToken: concat(sharedVolumeNamePrefix, padLeft(1, paddedLength, '0'))
    networkFeatures: NetworkFeatures
    proximityPlacementGroup: proximityPlacementGroup
    usageThreshold: (_1GiBInBytes * sharedVolumeSize)
    capacityPoolResourceId: resourceId('Microsoft.NetApp/netAppAccounts/capacityPools', ANFNetappAccount, CapacityPool)
    kerberosEnabled: false
    volumeSpecName: 'shared'
    throughputMibps: sharedVolumeThroughput
    subnetId: resourceId('Microsoft.Network/virtualNetworks/subnets', VirtualNetwork, DelegatedSubnet)
    exportPolicy: {
      rules: [
        {
          ruleIndex: 1
          unixReadOnly: false
          unixReadWrite: true
          cifs: false
          nfsv3: false
          nfsv41: true
          allowedClients: '0.0.0.0/0'
          kerberos5ReadOnly: false
          kerberos5ReadWrite: false
          kerberos5iReadOnly: false
          kerberos5iReadWrite: false
          kerberos5pReadOnly: false
          kerberos5pReadWrite: false
          hasRootAccess: true
        }
      ]
    }
    protocolTypes: [
      'NFSv4.1'
    ]
  }
}
var dataBackupVolumePayload = {
  name: dataBackupVolumeNamePrefix
  tags: volumeTag
  zones: zones
  properties: {
    creationToken: dataBackupVolumeNamePrefix
    networkFeatures: NetworkFeatures
    usageThreshold: (_1GiBInBytes * dataBackupVolumeSize)
    capacityPoolResourceId: resourceId('Microsoft.NetApp/netAppAccounts/capacityPools', ANFNetappAccount, CapacityPool)
    kerberosEnabled: false
    volumeSpecName: 'data-backup'
    throughputMibps: dataBackupVolumeThroughput
    subnetId: resourceId('Microsoft.Network/virtualNetworks/subnets', VirtualNetwork, DelegatedSubnet)
    exportPolicy: {
      rules: [
        {
          ruleIndex: 1
          unixReadOnly: false
          unixReadWrite: true
          cifs: false
          nfsv3: isNFSv3Enabled
          nfsv41: isNFSv41Enabled
          allowedClients: '0.0.0.0/0'
          kerberos5ReadOnly: false
          kerberos5ReadWrite: false
          kerberos5iReadOnly: false
          kerberos5iReadWrite: false
          kerberos5pReadOnly: false
          kerberos5pReadWrite: false
          hasRootAccess: true
        }
      ]
    }
    protocolTypes: [
      DataBackupAndLogBackupNFSVersion
    ]
  }
}
var logBackupVolumePayload = {
  name: logBackupVolumeNamePrefix
  tags: volumeTag
  zones: zones
  properties: {
    creationToken: logBackupVolumeNamePrefix
    networkFeatures: NetworkFeatures
    usageThreshold: (_1GiBInBytes * logBackupVolumeSize)
    capacityPoolResourceId: resourceId('Microsoft.NetApp/netAppAccounts/capacityPools', ANFNetappAccount, CapacityPool)
    kerberosEnabled: false
    volumeSpecName: 'log-backup'
    throughputMibps: logBackupVolumeThroughput
    subnetId: resourceId('Microsoft.Network/virtualNetworks/subnets', VirtualNetwork, DelegatedSubnet)
    exportPolicy: {
      rules: [
        {
          ruleIndex: 1
          unixReadOnly: false
          unixReadWrite: true
          cifs: false
          nfsv3: isNFSv3Enabled
          nfsv41: isNFSv41Enabled
          allowedClients: '0.0.0.0/0'
          kerberos5ReadOnly: false
          kerberos5ReadWrite: false
          kerberos5iReadOnly: false
          kerberos5iReadWrite: false
          kerberos5pReadOnly: false
          kerberos5pReadWrite: false
          hasRootAccess: true
        }
      ]
    }
    protocolTypes: [
      DataBackupAndLogBackupNFSVersion
    ]
  }
}
var emptyArray = []
var dataLogSharedPayloadArray = concat(
  array(dataVolumePayload),
  array(logVolumePayload),
  ((SharedSizeInGibibytes == 'none') ? emptyArray : array(sharedVolumePayload))
)
var dataLogSharedDataBackupPayloadArray = concat(
  dataLogSharedPayloadArray,
  ((DataBackupSizeInGibibytes == 'none') ? emptyArray : array(dataBackupVolumePayload))
)
var masterHostVolumesPayloadArray = concat(
  dataLogSharedDataBackupPayloadArray,
  ((LogBackupSizeInGibibytes == 'none') ? emptyArray : array(logBackupVolumePayload))
)

resource volumeGroupPrefix_1_paddedLength_0 'Microsoft.NetApp/netAppAccounts/volumeGroups@2023-11-01' = if (StartingSAPHostID == 1) {
  name: concat(volumeGroupPrefix, padLeft(1, paddedLength, '0'))
  location: location
  properties: {
    groupMetaData: {
      groupDescription: 'Volume Group for ${volumeGroupPrefix}${padLeft(1,paddedLength,'0')}'
      applicationType: SAPApplicationType
      applicationIdentifier: SAPSystemID
    }
    volumes: masterHostVolumesPayloadArray
  }
}

resource volumeGroupPrefix_2_paddedLength_0 'Microsoft.NetApp/netAppAccounts/volumeGroups@2023-09-01' = [
  for i in range(0, totalWorkerHosts): {
    name: concat(volumeGroupPrefix, padLeft((i + 2), paddedLength, '0'))
    location: location
    properties: {
      groupMetaData: {
        groupDescription: 'Volume Group for ${volumeGroupPrefix}${padLeft((i+2),paddedLength,'0')}'
        applicationType: SAPApplicationType
        applicationIdentifier: SAPSystemID
      }
      volumes: [
        {
          name: concat(dataVolumeNamePrefix, padLeft((i + 2), paddedLength, '0'))
          tags: volumeTag
          zones: (empty(ProximityPlacementGroupName)
            ? ((AvailabilityZone == 'None') ? [] : array(AvailabilityZone))
            : json('null'))
          properties: {
            creationToken: concat(dataVolumeNamePrefix, padLeft((i + 2), paddedLength, '0'))
            networkFeatures: NetworkFeatures
            proximityPlacementGroup: (empty(ProximityPlacementGroupName)
              ? json('null')
              : resourceId(
                  ProximityPlacementGroupResourceGroup,
                  'Microsoft.Compute/proximityPlacementGroups',
                  ProximityPlacementGroupName
                ))
            usageThreshold: (_1GiBInBytes * dataVolumeSize)
            capacityPoolResourceId: resourceId(
              'Microsoft.NetApp/netAppAccounts/capacityPools',
              ANFNetappAccount,
              CapacityPool
            )
            kerberosEnabled: false
            volumeSpecName: 'data'
            throughputMibps: dataVolumeThroughput
            subnetId: resourceId('Microsoft.Network/virtualNetworks/subnets', VirtualNetwork, DelegatedSubnet)
            exportPolicy: {
              rules: [
                {
                  ruleIndex: 1
                  unixReadOnly: false
                  unixReadWrite: true
                  cifs: false
                  nfsv3: false
                  nfsv41: true
                  allowedClients: '0.0.0.0/0'
                  kerberos5ReadOnly: false
                  kerberos5ReadWrite: false
                  kerberos5iReadOnly: false
                  kerberos5iReadWrite: false
                  kerberos5pReadOnly: false
                  kerberos5pReadWrite: false
                  hasRootAccess: true
                }
              ]
            }
            protocolTypes: [
              'NFSv4.1'
            ]
          }
        }
        {
          name: concat(logVolumeNamePrefix, padLeft((i + 2), paddedLength, '0'))
          tags: volumeTag
          zones: (empty(ProximityPlacementGroupName)
            ? ((AvailabilityZone == 'None') ? [] : array(AvailabilityZone))
            : json('null'))
          properties: {
            creationToken: concat(logVolumeNamePrefix, padLeft((i + 2), paddedLength, '0'))
            networkFeatures: NetworkFeatures
            proximityPlacementGroup: (empty(ProximityPlacementGroupName)
              ? json('null')
              : resourceId(
                  ProximityPlacementGroupResourceGroup,
                  'Microsoft.Compute/proximityPlacementGroups',
                  ProximityPlacementGroupName
                ))
            usageThreshold: (_1GiBInBytes * logVolumeSize)
            capacityPoolResourceId: resourceId(
              'Microsoft.NetApp/netAppAccounts/capacityPools',
              ANFNetappAccount,
              CapacityPool
            )
            kerberosEnabled: false
            volumeSpecName: 'log'
            throughputMibps: logVolumeThroughput
            subnetId: resourceId('Microsoft.Network/virtualNetworks/subnets', VirtualNetwork, DelegatedSubnet)
            exportPolicy: {
              rules: [
                {
                  ruleIndex: 1
                  unixReadOnly: false
                  unixReadWrite: true
                  cifs: false
                  nfsv3: false
                  nfsv41: true
                  allowedClients: '0.0.0.0/0'
                  kerberos5ReadOnly: false
                  kerberos5ReadWrite: false
                  kerberos5iReadOnly: false
                  kerberos5iReadWrite: false
                  kerberos5pReadOnly: false
                  kerberos5pReadWrite: false
                  hasRootAccess: true
                }
              ]
            }
            protocolTypes: [
              'NFSv4.1'
            ]
          }
        }
      ]
    }
  }
]
