metadata name = 'Key Vault Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure Key Vault (availability, saturation, and service API latency).'

targetScope = 'resourceGroup'

import { keyVaultConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Key Vault target configuration and threshold overrides.')
param config keyVaultConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Key Vault alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var vaultName = config.?name ?? last(split(config.vaultId, '/'))
var minAvailability = config.?minAvailabilityPercent ?? 99
var saturationThreshold = config.?saturationThresholdPercent ?? 75
var latencyThresholdMs = config.?latencyThresholdMs ?? 1000

resource availabilityAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = {
  name: '${namePrefix}-kv-${vaultName}-avail-low'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average availability for Key Vault ${vaultName} dropped below ${minAvailability}% over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.vaultId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'KeyVaultAvailabilityLow'
          metricNamespace: 'Microsoft.KeyVault/vaults'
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

resource saturationAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = {
  name: '${namePrefix}-kv-${vaultName}-saturation'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average saturation for Key Vault ${vaultName} exceeded ${saturationThreshold}% over 5 minutes (approaching throttling limits).'
    severity: 2
    enabled: enabled
    scopes: [
      config.vaultId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'KeyVaultSaturationHigh'
          metricNamespace: 'Microsoft.KeyVault/vaults'
          metricName: 'SaturationShoebox'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: saturationThreshold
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

resource latencyAlert 'Microsoft.Insights/metricAlerts@2026-01-01' = if (latencyThresholdMs > 0) {
  name: '${namePrefix}-kv-${vaultName}-latency-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average service API latency for Key Vault ${vaultName} exceeded ${latencyThresholdMs}ms over 15 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.vaultId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'KeyVaultApiLatencyHigh'
          metricNamespace: 'Microsoft.KeyVault/vaults'
          metricName: 'ServiceApiLatency'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: latencyThresholdMs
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

@description('Resource ID of the Key Vault availability alert rule.')
output availabilityAlertId string = availabilityAlert.id

@description('Resource ID of the Key Vault saturation alert rule.')
output saturationAlertId string = saturationAlert.id

@description('Resource ID of the Key Vault API latency alert rule, or empty string if disabled.')
output latencyAlertId string = latencyThresholdMs > 0 ? latencyAlert.id : ''
