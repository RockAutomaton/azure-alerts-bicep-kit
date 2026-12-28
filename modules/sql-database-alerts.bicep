metadata name = 'Azure SQL Database Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure SQL Database (vCore CPU, optional DTU, storage percent, deadlocks, and failed system connections).'

targetScope = 'resourceGroup'

import { sqlDatabaseConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Azure SQL Database target configuration and threshold overrides.')
param config sqlDatabaseConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Azure SQL Database alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var dbName = config.?name ?? last(split(config.databaseId, '/'))
var cpuThreshold = config.?cpuThresholdPercent ?? 85
var dtuThreshold = config.?dtuThresholdPercent ?? 0
var storageThreshold = config.?storageThresholdPercent ?? 85
var deadlockThreshold = config.?deadlockThreshold ?? 1
var failedConnectionsThreshold = config.?failedConnectionsThreshold ?? 5

resource cpuAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (cpuThreshold > 0) {
  name: '${namePrefix}-sql-${dbName}-cpu-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average CPU percentage for Azure SQL Database ${dbName} exceeded ${cpuThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.databaseId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'SqlCpuHigh'
          metricNamespace: 'Microsoft.Sql/servers/databases'
          metricName: 'cpu_percent'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: cpuThreshold
        }
      ]
    }
    actions: [
      {
        actionGroupId: warningActionGroupId
      }
    ]
  }
}

resource dtuAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (dtuThreshold > 0) {
  name: '${namePrefix}-sql-${dbName}-dtu-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average DTU consumption for Azure SQL Database ${dbName} exceeded ${dtuThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.databaseId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'SqlDtuHigh'
          metricNamespace: 'Microsoft.Sql/servers/databases'
          metricName: 'dtu_consumption_percent'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: dtuThreshold
        }
      ]
    }
    actions: [
      {
        actionGroupId: warningActionGroupId
      }
    ]
  }
}

resource storageAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (storageThreshold > 0) {
  name: '${namePrefix}-sql-${dbName}-storage-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Maximum storage utilization for Azure SQL Database ${dbName} reached ${storageThreshold}% over 15 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.databaseId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'SqlStorageHigh'
          metricNamespace: 'Microsoft.Sql/servers/databases'
          metricName: 'storage_percent'
          timeAggregation: 'Maximum'
          operator: 'GreaterThanOrEqual'
          threshold: storageThreshold
        }
      ]
    }
    actions: [
      {
        actionGroupId: criticalActionGroupId
      }
    ]
  }
}

resource deadlockAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (deadlockThreshold > 0) {
  name: '${namePrefix}-sql-${dbName}-deadlocks'
  location: 'global'
  tags: tags
  properties: {
    description: 'Azure SQL Database ${dbName} recorded at least ${deadlockThreshold} deadlock(s) over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.databaseId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'SqlDeadlocks'
          metricNamespace: 'Microsoft.Sql/servers/databases'
          metricName: 'deadlock'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: deadlockThreshold
        }
      ]
    }
    actions: [
      {
        actionGroupId: warningActionGroupId
      }
    ]
  }
}

resource failedConnectionsAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (failedConnectionsThreshold > 0) {
  name: '${namePrefix}-sql-${dbName}-conn-failed'
  location: 'global'
  tags: tags
  properties: {
    description: 'Azure SQL Database ${dbName} recorded at least ${failedConnectionsThreshold} failed system connections over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.databaseId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'SqlFailedConnections'
          metricNamespace: 'Microsoft.Sql/servers/databases'
          metricName: 'connection_failed'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: failedConnectionsThreshold
        }
      ]
    }
    actions: [
      {
        actionGroupId: criticalActionGroupId
      }
    ]
  }
}

@description('Resource ID of the SQL CPU alert rule, or empty string if disabled.')
output cpuAlertId string = cpuThreshold > 0 ? cpuAlert.id : ''

@description('Resource ID of the SQL DTU alert rule, or empty string if disabled.')
output dtuAlertId string = dtuThreshold > 0 ? dtuAlert.id : ''

@description('Resource ID of the SQL storage alert rule, or empty string if disabled.')
output storageAlertId string = storageThreshold > 0 ? storageAlert.id : ''

@description('Resource ID of the SQL deadlock alert rule, or empty string if disabled.')
output deadlockAlertId string = deadlockThreshold > 0 ? deadlockAlert.id : ''

@description('Resource ID of the SQL failed connections alert rule, or empty string if disabled.')
output failedConnectionsAlertId string = failedConnectionsThreshold > 0 ? failedConnectionsAlert.id : ''
