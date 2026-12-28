metadata name = 'Azure Cache for Redis Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure Cache for Redis (used memory percentage, server load, and optional connected clients).'

targetScope = 'resourceGroup'

import { redisCacheConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Azure Cache for Redis target configuration and threshold overrides.')
param config redisCacheConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Redis cache alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var cacheName = config.?name ?? last(split(config.cacheId, '/'))
var usedMemoryThreshold = config.?usedMemoryThresholdPercent ?? 85
var serverLoadThreshold = config.?serverLoadThresholdPercent ?? 80
var connectedClientsThreshold = config.?connectedClientsThreshold ?? 0

resource usedMemoryAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = {
  name: '${namePrefix}-redis-${cacheName}-mem-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average used memory percentage for Redis cache ${cacheName} exceeded ${usedMemoryThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.cacheId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'RedisUsedMemoryHigh'
          metricNamespace: 'Microsoft.Cache/redis'
          metricName: 'usedmemorypercentage'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: usedMemoryThreshold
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

resource serverLoadAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = {
  name: '${namePrefix}-redis-${cacheName}-server-load'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average server load for Redis cache ${cacheName} exceeded ${serverLoadThreshold}% over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.cacheId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'RedisServerLoadHigh'
          metricNamespace: 'Microsoft.Cache/redis'
          metricName: 'serverLoad'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: serverLoadThreshold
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

resource connectedClientsAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = if (connectedClientsThreshold > 0) {
  name: '${namePrefix}-redis-${cacheName}-conns-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Maximum connected clients for Redis cache ${cacheName} reached ${connectedClientsThreshold} over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.cacheId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'RedisConnectedClientsHigh'
          metricNamespace: 'Microsoft.Cache/redis'
          metricName: 'connectedclients'
          timeAggregation: 'Maximum'
          operator: 'GreaterThanOrEqual'
          threshold: connectedClientsThreshold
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

@description('Resource ID of the Redis used memory alert rule.')
output usedMemoryAlertId string = usedMemoryAlert.id

@description('Resource ID of the Redis server load alert rule.')
output serverLoadAlertId string = serverLoadAlert.id

@description('Resource ID of the Redis connected clients alert rule, or empty string if disabled.')
output connectedClientsAlertId string = connectedClientsThreshold > 0 ? connectedClientsAlert.id : ''
