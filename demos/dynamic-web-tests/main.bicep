@description('The name of the underlying Application Insights resource.')
param appName string

@description('Location for all resources.')
param location string = resourceGroup().location

@description('The name of the action group.')
param actionGroupName string = 'newActionGroup'

@description('The short name of the action group.')
param actionGroupShortName string = 'newAcg'

@description('The text you would like to find.')
param pingText string = ''

@description('The id of the underlying Application Insights resource.')
param appInsightsResource string

@description('The list of web tests to run. See the README for the schema of test descriptor object.')
param tests array

@description('A list of strings representing the email addresses to send alerts to.')
param emails array

resource tests_0_name 'Microsoft.Insights/webtests@2015-05-01' = {
  name: tests[0].name
  location: location
  tags: {
    'hidden-link:${appInsightsResource}': 'Resource'
  }
  properties: {
    Name: tests[0].name
    Description: tests[0].description
    Enabled: true
    Frequency: tests[0].frequency_secs
    Timeout: tests[0].timeout_secs
    Kind: 'ping'
    Locations: tests[0].locations
    Configuration: {
      WebTest: '<WebTest   Name="${tests[0].name}"   Enabled="True"         CssProjectStructure=""    CssIteration=""  Timeout="120"  WorkItemIds=""         xmlns="http://microsoft.com/schemas/VisualStudio/TeamTest/2010"         Description=""  CredentialUserName=""  CredentialPassword=""         PreAuthenticate="True"  Proxy="default"  StopOnError="False"         RecordedResultFile=""  ResultsLocale="">  <Items>  <Request Method="GET"    Version="1.1"  Url="${tests[0].url}" ThinkTime="0"  Timeout="300" ParseDependentRequests="True"         FollowRedirects="True" RecordResult="True" Cache="False"         ResponseTimeGoal="0"  Encoding="utf-8"  ExpectedHttpStatusCode="${tests[0].expected}"         ExpectedResponseUrl="" ReportingName="" IgnoreHttpStatusCode="False" />        </Items>  <ValidationRules> <ValidationRule  Classname="Microsoft.VisualStudio.TestTools.WebTesting.Rules.ValidationRuleFindText, Microsoft.VisualStudio.QualityTools.WebTestFramework, Version=10.0.0.0, Culture=neutral, PublicKeyToken=b03f5f7f11d50a3a" DisplayName="Find Text"         Description="Verifies the existence of the specified text in the response."         Level="High"  ExecutionOrder="BeforeDependents">  <RuleParameters>        <RuleParameter Name="FindText" Value="${pingText}" />  <RuleParameter Name="IgnoreCase" Value="False" />  <RuleParameter Name="UseRegularExpression" Value="False" />  <RuleParameter Name="PassIfTextFound" Value="True" />  </RuleParameters> </ValidationRule>  </ValidationRules>  </WebTest>'
    }
    SyntheticMonitorId: tests[0].name
  }
}

resource actionGroup 'microsoft.insights/actionGroups@2019-06-01' = {
  name: actionGroupName
  location: 'global'
  properties: {
    groupShortName: actionGroupShortName
    enabled: true
    emailReceivers: [
      {
        name: 'testName'
        emailAddress: emails[0]
        useCommonAlertSchema: true
      }
    ]
  }
}

resource tests_0_name_alert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${tests[0].name}alert'
  location: 'global'
  tags: {
    'hidden-link:${resourceId('microsoft.insights/components/',appName)}': 'Resource'
    'hidden-link:${tests_0_name.id}': 'Resource'
  }
  properties: {
    description: tests[0].description
    severity: 1
    enabled: true
    scopes: [
      tests_0_name.id
      appInsightsResource
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.WebtestLocationAvailabilityCriteria'
      webTestId: tests_0_name.id
      componentId: appInsightsResource
      failedLocationCount: tests[0].failedLocationCount
    }
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
  }
}
