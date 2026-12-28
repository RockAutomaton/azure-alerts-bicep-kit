metadata name = 'Application Gateway Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure Application Gateway (unhealthy backend hosts, HTTP 5xx responses, and failed requests).'

targetScope = 'resourceGroup'

import { appGatewayConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Application Gateway target configuration and threshold overrides.')
param config appGatewayConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Application Gateway alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var gatewayName = config.?name ?? last(split(config.gatewayId, '/'))
var unhealthyHostThreshold = config.?unhealthyHostThreshold ?? 1
var http5xxThreshold = config.?http5xxThreshold ?? 10
var failedRequestsThreshold = config.?failedRequestsThreshold ?? 10

resource unhealthyHostsAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-agw-${gatewayName}-unhealthy-hosts'
  location: 'global'
  tags: tags
  properties: {
    description: 'Application Gateway ${gatewayName} reported at least ${unhealthyHostThreshold} unhealthy backend host(s) over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.gatewayId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AppGatewayUnhealthyHosts'
          metricNamespace: 'Microsoft.Network/applicationGateways'
          metricName: 'UnhealthyHostCount'
          timeAggregation: 'Average'
          operator: 'GreaterThanOrEqual'
          threshold: unhealthyHostThreshold
          dimensions: [
            {
              name: 'BackendSettingsPool'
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
        actionGroupId: criticalActionGroupId
      }
    ]
  }
}

resource http5xxAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (http5xxThreshold > 0) {
  name: '${namePrefix}-agw-${gatewayName}-http-5xx'
  location: 'global'
  tags: tags
  properties: {
    description: 'Application Gateway ${gatewayName} served at least ${http5xxThreshold} HTTP 5xx responses over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.gatewayId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AppGatewayHttp5xx'
          metricNamespace: 'Microsoft.Network/applicationGateways'
          metricName: 'ResponseStatus'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: http5xxThreshold
          dimensions: [
            {
              name: 'HttpStatusGroup'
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

resource failedRequestsAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (failedRequestsThreshold > 0) {
  name: '${namePrefix}-agw-${gatewayName}-failed-reqs'
  location: 'global'
  tags: tags
  properties: {
    description: 'Application Gateway ${gatewayName} recorded at least ${failedRequestsThreshold} failed requests in a backend pool over 15 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.gatewayId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AppGatewayFailedRequests'
          metricNamespace: 'Microsoft.Network/applicationGateways'
          metricName: 'FailedRequests'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: failedRequestsThreshold
          dimensions: [
            {
              name: 'BackendSettingsPool'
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

@description('Resource ID of the Application Gateway unhealthy hosts alert rule.')
output unhealthyHostsAlertId string = unhealthyHostsAlert.id

@description('Resource ID of the Application Gateway HTTP 5xx alert rule, or empty string if disabled.')
output http5xxAlertId string = http5xxThreshold > 0 ? http5xxAlert.id : ''

@description('Resource ID of the Application Gateway failed requests alert rule, or empty string if disabled.')
output failedRequestsAlertId string = failedRequestsThreshold > 0 ? failedRequestsAlert.id : ''
