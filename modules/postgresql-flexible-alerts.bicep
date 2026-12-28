metadata name = 'PostgreSQL Flexible Server Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure Database for PostgreSQL Flexible Server (CPU, memory, storage, disk IOPS, and optional active connections).'

targetScope = 'resourceGroup'

import { postgresFlexibleConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('PostgreSQL Flexible Server target configuration and threshold overrides.')
param config postgresFlexibleConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all PostgreSQL alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var pgName = config.?name ?? last(split(config.serverId, '/'))
var cpuThreshold = config.?cpuThresholdPercent ?? 85
var memoryThreshold = config.?memoryThresholdPercent ?? 85
var storageThreshold = config.?storageThresholdPercent ?? 85
var iopsThreshold = config.?iopsThresholdPercent ?? 85
var activeConnectionsThreshold = config.?activeConnectionsThreshold ?? 0

resource cpuAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = {
  name: '${namePrefix}-pg-${pgName}-cpu-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average CPU percentage for PostgreSQL Flexible Server ${pgName} exceeded ${cpuThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.serverId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'PostgresCpuHigh'
          metricNamespace: 'Microsoft.DBforPostgreSQL/flexibleServers'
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

resource memoryAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = {
  name: '${namePrefix}-pg-${pgName}-mem-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average memory percentage for PostgreSQL Flexible Server ${pgName} exceeded ${memoryThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.serverId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'PostgresMemoryHigh'
          metricNamespace: 'Microsoft.DBforPostgreSQL/flexibleServers'
          metricName: 'memory_percent'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: memoryThreshold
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

resource storageAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = {
  name: '${namePrefix}-pg-${pgName}-storage-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Maximum storage percentage for PostgreSQL Flexible Server ${pgName} reached ${storageThreshold}% over 15 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.serverId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'PostgresStorageHigh'
          metricNamespace: 'Microsoft.DBforPostgreSQL/flexibleServers'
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

resource iopsAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = if (iopsThreshold > 0) {
  name: '${namePrefix}-pg-${pgName}-iops-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average disk IOPS consumed percentage for PostgreSQL Flexible Server ${pgName} exceeded ${iopsThreshold}% over 15 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.serverId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'PostgresIopsHigh'
          metricNamespace: 'Microsoft.DBforPostgreSQL/flexibleServers'
          metricName: 'disk_iops_consumed_percentage'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: iopsThreshold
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

resource activeConnectionsAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = if (activeConnectionsThreshold > 0) {
  name: '${namePrefix}-pg-${pgName}-conns-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Maximum active connections for PostgreSQL Flexible Server ${pgName} reached ${activeConnectionsThreshold} over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.serverId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'PostgresActiveConnectionsHigh'
          metricNamespace: 'Microsoft.DBforPostgreSQL/flexibleServers'
          metricName: 'active_connections'
          timeAggregation: 'Maximum'
          operator: 'GreaterThanOrEqual'
          threshold: activeConnectionsThreshold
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

@description('Resource ID of the PostgreSQL CPU alert rule.')
output cpuAlertId string = cpuAlert.id

@description('Resource ID of the PostgreSQL memory alert rule.')
output memoryAlertId string = memoryAlert.id

@description('Resource ID of the PostgreSQL storage alert rule.')
output storageAlertId string = storageAlert.id

@description('Resource ID of the PostgreSQL disk IOPS alert rule, or empty string if disabled.')
output iopsAlertId string = iopsThreshold > 0 ? iopsAlert.id : ''

@description('Resource ID of the PostgreSQL active connections alert rule, or empty string if disabled.')
output activeConnectionsAlertId string = activeConnectionsThreshold > 0 ? activeConnectionsAlert.id : ''
