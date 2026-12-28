metadata name = 'Service Bus DLQ and Reliability Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure Service Bus namespaces (DLQ depth warning/critical, server errors, and throttled requests) split by EntityName.'

targetScope = 'resourceGroup'

import { serviceBusConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Service Bus namespace target configuration and threshold overrides.')
param config serviceBusConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Service Bus alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var namespaceName = config.?name ?? last(split(config.namespaceId, '/'))
var dlqWarningThreshold = config.?dlqWarningThreshold ?? 1
var dlqCriticalThreshold = config.?dlqCriticalThreshold ?? 50
var entityNames = config.?entityNames ?? [
  '*'
]
var serverErrorsThreshold = config.?serverErrorsThreshold ?? 5
var throttledRequestsThreshold = config.?throttledRequestsThreshold ?? 20

resource dlqWarningAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-sb-${namespaceName}-dlq-warn'
  location: 'global'
  tags: tags
  properties: {
    description: 'Service Bus namespace ${namespaceName} has at least ${dlqWarningThreshold} dead-lettered message(s) in an entity over 5 minutes. Runbook: docs/runbooks/service-bus-dlq.md'
    severity: 2
    enabled: enabled
    scopes: [
      config.namespaceId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'DlqDepthWarning'
          metricNamespace: 'Microsoft.ServiceBus/namespaces'
          metricName: 'DeadletteredMessages'
          timeAggregation: 'Maximum'
          operator: 'GreaterThanOrEqual'
          threshold: dlqWarningThreshold
          dimensions: [
            {
              name: 'EntityName'
              operator: 'Include'
              values: entityNames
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

resource dlqCriticalAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-sb-${namespaceName}-dlq-crit'
  location: 'global'
  tags: tags
  properties: {
    description: 'Service Bus namespace ${namespaceName} has at least ${dlqCriticalThreshold} dead-lettered messages in an entity over 5 minutes. Runbook: docs/runbooks/service-bus-dlq.md'
    severity: 1
    enabled: enabled
    scopes: [
      config.namespaceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'DlqDepthCritical'
          metricNamespace: 'Microsoft.ServiceBus/namespaces'
          metricName: 'DeadletteredMessages'
          timeAggregation: 'Maximum'
          operator: 'GreaterThanOrEqual'
          threshold: dlqCriticalThreshold
          dimensions: [
            {
              name: 'EntityName'
              operator: 'Include'
              values: entityNames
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

resource serverErrorsAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (serverErrorsThreshold > 0) {
  name: '${namePrefix}-sb-${namespaceName}-server-errors'
  location: 'global'
  tags: tags
  properties: {
    description: 'Service Bus namespace ${namespaceName} recorded at least ${serverErrorsThreshold} server errors over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.namespaceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'ServiceBusServerErrors'
          metricNamespace: 'Microsoft.ServiceBus/namespaces'
          metricName: 'ServerErrors'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: serverErrorsThreshold
          dimensions: [
            {
              name: 'EntityName'
              operator: 'Include'
              values: entityNames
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

resource throttledRequestsAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (throttledRequestsThreshold > 0) {
  name: '${namePrefix}-sb-${namespaceName}-throttled'
  location: 'global'
  tags: tags
  properties: {
    description: 'Service Bus namespace ${namespaceName} recorded at least ${throttledRequestsThreshold} throttled requests over 15 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.namespaceId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'ServiceBusThrottledRequests'
          metricNamespace: 'Microsoft.ServiceBus/namespaces'
          metricName: 'ThrottledRequests'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: throttledRequestsThreshold
          dimensions: [
            {
              name: 'EntityName'
              operator: 'Include'
              values: entityNames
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

@description('Resource ID of the DLQ warning alert rule.')
output dlqWarningAlertId string = dlqWarningAlert.id

@description('Resource ID of the DLQ critical alert rule.')
output dlqCriticalAlertId string = dlqCriticalAlert.id

@description('Resource ID of the server errors alert rule, or empty string if disabled.')
output serverErrorsAlertId string = serverErrorsThreshold > 0 ? serverErrorsAlert.id : ''

@description('Resource ID of the throttled requests alert rule, or empty string if disabled.')
output throttledRequestsAlertId string = throttledRequestsThreshold > 0 ? throttledRequestsAlert.id : ''
