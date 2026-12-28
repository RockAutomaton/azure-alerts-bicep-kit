metadata name = 'Log Analytics Ingestion Alerts'
metadata description = 'Deploys scheduled query (KQL) FinOps alerts for Log Analytics workspaces (48-hour billable ingestion spike per DataType and 24-hour billable cap).'

targetScope = 'resourceGroup'

import { logAnalyticsIngestionConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Default Azure region used when config.workspaceLocation is omitted.')
param defaultLocation string = resourceGroup().location

@description('Log Analytics workspace target configuration and threshold overrides.')
param config logAnalyticsIngestionConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Log Analytics alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var workspaceName = config.?name ?? last(split(config.workspaceId, '/'))
var workspaceLocation = config.?workspaceLocation ?? defaultLocation
var spikeMultiplier = config.?spikeMultiplier ?? 3
var minSpikeHourlyMb = config.?minSpikeHourlyMb ?? 1024
var dailyCapGb = config.?dailyCapGb ?? 25
var skipQueryValidation = config.?skipQueryValidation ?? true

// Build KQL with join() instead of raw triple-quoted strings so Bicep interpolates thresholds.
var ingestionSpikeQuery = join(
  [
    'let spikeMultiplier = ${spikeMultiplier}.0;'
    'let minHourlyMB = ${minSpikeHourlyMb}.0;'
    'let currentHour = Usage'
    '  | where TimeGenerated > ago(1h) and IsBillable == true'
    '  | summarize CurrentHourMB = round(sum(Quantity), 2) by DataType;'
    'let baseline = Usage'
    '  | where TimeGenerated between (ago(48h) .. ago(1h)) and IsBillable == true'
    '  | summarize BaselineTotalMB = sum(Quantity) by DataType'
    '  | extend BaselineAvgMB = round(BaselineTotalMB / 47.0, 2);'
    'currentHour'
    '| join kind=leftouter baseline on DataType'
    '| extend BaselineAvgMB = coalesce(BaselineAvgMB, 0.0)'
    '| extend SpikeRatio = iff(BaselineAvgMB > 0.0, round(CurrentHourMB / BaselineAvgMB, 2), CurrentHourMB)'
    '| where CurrentHourMB >= minHourlyMB and (BaselineAvgMB == 0.0 or SpikeRatio >= spikeMultiplier)'
    '| project DataType, CurrentHourMB, BaselineAvgMB, SpikeRatio'
  ],
  '\n'
)

var dailyCapQuery = join(
  [
    'Usage'
    '| where IsBillable == true'
    '| summarize TotalBillableGB = round(sum(Quantity) / 1024.0, 2)'
  ],
  '\n'
)

resource ingestionSpikeAlert 'Microsoft.Insights/scheduledQueryRules@2023-12-01' = {
  name: '${namePrefix}-law-${workspaceName}-ingestion-spike'
  location: workspaceLocation
  tags: tags
  properties: {
    description: 'Billable Log Analytics ingestion in ${workspaceName} spiked >= ${spikeMultiplier}x the 47-hour rolling average (floor: ${minSpikeHourlyMb} MB/hr) for one or more DataType tables. Runbook: docs/runbooks/log-analytics-ingestion-spike.md'
    severity: 2
    enabled: enabled
    scopes: [
      config.workspaceId
    ]
    evaluationFrequency: 'PT1H'
    windowSize: 'PT1H'
    // Azure Monitor caps scheduledQueryRules lookback at 48 hours (P2D).
    overrideQueryTimeRange: 'P2D'
    // Keep autoMitigate enabled for stateful alerts (mutually exclusive with muteActionsDuration).
    autoMitigate: true
    skipQueryValidation: skipQueryValidation
    criteria: {
      allOf: [
        {
          query: ingestionSpikeQuery
          timeAggregation: 'Count'
          operator: 'GreaterThan'
          threshold: 0
          dimensions: [
            {
              name: 'DataType'
              operator: 'Include'
              values: [
                '*'
              ]
            }
          ]
          failingPeriods: {
            numberOfEvaluationPeriods: 1
            minFailingPeriodsToAlert: 1
          }
        }
      ]
    }
    actions: {
      actionGroups: [
        warningActionGroupId
      ]
      customProperties: {
        alertCategory: 'LogAnalyticsIngestionSpike'
        workspaceName: workspaceName
        spikeMultiplier: string(spikeMultiplier)
        minSpikeHourlyMb: string(minSpikeHourlyMb)
        runbook: 'docs/runbooks/log-analytics-ingestion-spike.md'
      }
    }
  }
}

resource dailyCapAlert 'Microsoft.Insights/scheduledQueryRules@2023-12-01' = if (dailyCapGb > 0) {
  name: '${namePrefix}-law-${workspaceName}-daily-cap'
  location: workspaceLocation
  tags: tags
  properties: {
    description: '24-hour billable Log Analytics ingestion in ${workspaceName} reached or exceeded the ${dailyCapGb} GB FinOps guardrail. Runbook: docs/runbooks/log-analytics-ingestion-spike.md'
    severity: 1
    enabled: enabled
    scopes: [
      config.workspaceId
    ]
    evaluationFrequency: 'PT1H'
    windowSize: 'P1D'
    autoMitigate: true
    skipQueryValidation: skipQueryValidation
    criteria: {
      allOf: [
        {
          query: dailyCapQuery
          timeAggregation: 'Maximum'
          metricMeasureColumn: 'TotalBillableGB'
          operator: 'GreaterThanOrEqual'
          threshold: dailyCapGb
          failingPeriods: {
            numberOfEvaluationPeriods: 1
            minFailingPeriodsToAlert: 1
          }
        }
      ]
    }
    actions: {
      actionGroups: [
        criticalActionGroupId
      ]
      customProperties: {
        alertCategory: 'LogAnalyticsDailyCap'
        workspaceName: workspaceName
        dailyCapGb: string(dailyCapGb)
        runbook: 'docs/runbooks/log-analytics-ingestion-spike.md'
      }
    }
  }
}

@description('Resource ID of the billable ingestion spike KQL alert rule.')
output ingestionSpikeAlertId string = ingestionSpikeAlert.id

@description('Resource ID of the 24-hour billable ingestion cap KQL alert rule, or empty string if disabled.')
output dailyCapAlertId string = dailyCapGb > 0 ? dailyCapAlert.id : ''
