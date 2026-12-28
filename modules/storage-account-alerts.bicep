metadata name = 'Storage Account Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure Storage accounts (availability, E2E latency, and throttling/server-error transactions).'

targetScope = 'resourceGroup'

import { storageAccountConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Storage Account target configuration and threshold overrides.')
param config storageAccountConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Storage Account alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var storageName = config.?name ?? last(split(config.storageAccountId, '/'))
var minAvailability = config.?minAvailabilityPercent ?? 99
var e2eLatencyThresholdMs = config.?e2eLatencyThresholdMs ?? 1000
var errorTransactionsThreshold = config.?errorTransactionsThreshold ?? 10

resource availabilityAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-st-${storageName}-avail-low'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average availability for Storage Account ${storageName} dropped below ${minAvailability}% over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.storageAccountId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'StorageAvailabilityLow'
          metricNamespace: 'Microsoft.Storage/storageAccounts'
          metricName: 'Availability'
          timeAggregation: 'Average'
          operator: 'LessThan'
          threshold: minAvailability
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

resource latencyAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (e2eLatencyThresholdMs > 0) {
  name: '${namePrefix}-st-${storageName}-latency-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average successful E2E latency for Storage Account ${storageName} exceeded ${e2eLatencyThresholdMs}ms over 15 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.storageAccountId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'StorageSuccessE2ELatencyHigh'
          metricNamespace: 'Microsoft.Storage/storageAccounts'
          metricName: 'SuccessE2ELatency'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: e2eLatencyThresholdMs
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

resource transactionErrorsAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (errorTransactionsThreshold > 0) {
  name: '${namePrefix}-st-${storageName}-tx-errors'
  location: 'global'
  tags: tags
  properties: {
    description: 'Storage Account ${storageName} recorded at least ${errorTransactionsThreshold} throttling or server-error transactions over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.storageAccountId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'StorageErrorTransactions'
          metricNamespace: 'Microsoft.Storage/storageAccounts'
          metricName: 'Transactions'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: errorTransactionsThreshold
          dimensions: [
            {
              name: 'ResponseType'
              operator: 'Include'
              values: [
                'ClientThrottlingError'
                'ServerBusyError'
                'ServerTimeoutError'
                'ServerOtherError'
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

@description('Resource ID of the Storage availability alert rule.')
output availabilityAlertId string = availabilityAlert.id

@description('Resource ID of the Storage E2E latency alert rule, or empty string if disabled.')
output latencyAlertId string = e2eLatencyThresholdMs > 0 ? latencyAlert.id : ''

@description('Resource ID of the Storage throttling/server-error transactions alert rule, or empty string if disabled.')
output transactionErrorsAlertId string = errorTransactionsThreshold > 0 ? transactionErrorsAlert.id : ''
