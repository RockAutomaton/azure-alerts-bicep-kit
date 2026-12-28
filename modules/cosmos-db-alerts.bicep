metadata name = 'Azure Cosmos DB Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure Cosmos DB accounts (Normalized RU Consumption per collection, HTTP 429 throttling, and server-side latency).'

targetScope = 'resourceGroup'

import { cosmosDbConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Cosmos DB account target configuration and threshold overrides.')
param config cosmosDbConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Cosmos DB alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var cosmosName = config.?name ?? last(split(config.accountId, '/'))
var normalizedRuThreshold = config.?normalizedRuThresholdPercent ?? 85
var throttled429Threshold = config.?throttled429Threshold ?? 10
var serverLatencyThresholdMs = config.?serverLatencyThresholdMs ?? 50

resource normalizedRuAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-cosmos-${cosmosName}-ru-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Maximum Normalized RU Consumption for Cosmos DB account ${cosmosName} reached ${normalizedRuThreshold}% on a collection over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.accountId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'CosmosNormalizedRuHigh'
          metricNamespace: 'Microsoft.DocumentDB/databaseAccounts'
          metricName: 'NormalizedRUConsumption'
          timeAggregation: 'Maximum'
          operator: 'GreaterThanOrEqual'
          threshold: normalizedRuThreshold
          dimensions: [
            {
              name: 'CollectionName'
              operator: 'Include'
              values: [
                '*'
              ]
            }
          ]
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

resource throttled429Alert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (throttled429Threshold > 0) {
  name: '${namePrefix}-cosmos-${cosmosName}-http-429'
  location: 'global'
  tags: tags
  properties: {
    description: 'Cosmos DB account ${cosmosName} returned at least ${throttled429Threshold} HTTP 429 rate-limited responses over 5 minutes. Runbook: docs/runbooks/cosmos-db-throttling.md'
    severity: 1
    enabled: enabled
    scopes: [
      config.accountId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'CosmosHttp429Throttling'
          metricNamespace: 'Microsoft.DocumentDB/databaseAccounts'
          metricName: 'TotalRequests'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: throttled429Threshold
          dimensions: [
            {
              name: 'StatusCode'
              operator: 'Include'
              values: [
                '429'
              ]
            }
          ]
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

resource serverLatencyAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (serverLatencyThresholdMs > 0) {
  name: '${namePrefix}-cosmos-${cosmosName}-latency-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average server-side latency for Cosmos DB account ${cosmosName} exceeded ${serverLatencyThresholdMs}ms over 15 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.accountId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'CosmosServerSideLatencyHigh'
          metricNamespace: 'Microsoft.DocumentDB/databaseAccounts'
          metricName: 'ServerSideLatency'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: serverLatencyThresholdMs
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

@description('Resource ID of the Cosmos DB Normalized RU alert rule.')
output normalizedRuAlertId string = normalizedRuAlert.id

@description('Resource ID of the Cosmos DB HTTP 429 throttling alert rule, or empty string if disabled.')
output throttled429AlertId string = throttled429Threshold > 0 ? throttled429Alert.id : ''

@description('Resource ID of the Cosmos DB server-side latency alert rule, or empty string if disabled.')
output serverLatencyAlertId string = serverLatencyThresholdMs > 0 ? serverLatencyAlert.id : ''
