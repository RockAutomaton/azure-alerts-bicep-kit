metadata name = 'Container Apps Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure Container Apps (CPU, memory, restart loops, HTTP 5xx, and optional minimum replicas).'

targetScope = 'resourceGroup'

import { containerAppTargetConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Container App target configuration and threshold overrides.')
param target containerAppTargetConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Container App alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var appName = target.?name ?? last(split(target.resourceId, '/'))
var cpuThreshold = target.?cpuThresholdPercent ?? 85
var memoryThreshold = target.?memoryThresholdPercent ?? 85
var restartThreshold = target.?restartCountThreshold ?? 3
var http5xxThreshold = target.?http5xxThreshold ?? 10
var minReplicasThreshold = target.?minReplicasThreshold ?? 0

resource cpuHighAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-ca-${appName}-cpu-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average CPU utilization for Container App ${appName} exceeded ${cpuThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      target.resourceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'HighCpuPercentage'
          metricNamespace: 'Microsoft.App/containerApps'
          metricName: 'CpuPercentage'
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

resource memoryHighAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-ca-${appName}-mem-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average memory utilization for Container App ${appName} exceeded ${memoryThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      target.resourceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'HighMemoryPercentage'
          metricNamespace: 'Microsoft.App/containerApps'
          metricName: 'MemoryPercentage'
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

resource restartsAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-ca-${appName}-restarts'
  location: 'global'
  tags: tags
  properties: {
    description: 'Container App ${appName} recorded at least ${restartThreshold} container restarts in 15 minutes (possible crash loop or OOM). Runbook: docs/runbooks/container-apps-crash-loop.md'
    severity: 1
    enabled: enabled
    scopes: [
      target.resourceId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'ContainerRestartLoop'
          metricNamespace: 'Microsoft.App/containerApps'
          metricName: 'RestartCount'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: restartThreshold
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

resource http5xxAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (http5xxThreshold > 0) {
  name: '${namePrefix}-ca-${appName}-http-5xx'
  location: 'global'
  tags: tags
  properties: {
    description: 'Container App ${appName} returned at least ${http5xxThreshold} HTTP 5xx responses over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      target.resourceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'Http5xxBurst'
          metricNamespace: 'Microsoft.App/containerApps'
          metricName: 'Requests'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: http5xxThreshold
          dimensions: [
            {
              name: 'statusCodeCategory'
              operator: 'Include'
              values: [
                '5xx'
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

resource minReplicasAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (minReplicasThreshold > 0) {
  name: '${namePrefix}-ca-${appName}-replicas-low'
  location: 'global'
  tags: tags
  properties: {
    description: 'Container App ${appName} average replica count dropped below ${minReplicasThreshold} over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      target.resourceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'LowReplicaCount'
          metricNamespace: 'Microsoft.App/containerApps'
          metricName: 'Replicas'
          timeAggregation: 'Average'
          operator: 'LessThan'
          threshold: minReplicasThreshold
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

@description('Resource ID of the CPU utilization alert rule.')
output cpuAlertId string = cpuHighAlert.id

@description('Resource ID of the memory utilization alert rule.')
output memoryAlertId string = memoryHighAlert.id

@description('Resource ID of the restart loop alert rule.')
output restartAlertId string = restartsAlert.id

@description('Resource ID of the HTTP 5xx alert rule, or empty string if disabled.')
output http5xxAlertId string = http5xxThreshold > 0 ? http5xxAlert.id : ''

@description('Resource ID of the minimum replicas alert rule, or empty string if disabled.')
output minReplicasAlertId string = minReplicasThreshold > 0 ? minReplicasAlert.id : ''
