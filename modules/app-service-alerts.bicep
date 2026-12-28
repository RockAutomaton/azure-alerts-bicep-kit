metadata name = 'App Service and Plan Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for App Service sites (Http5xx, HttpResponseTime) and optional App Service Plans (CpuPercentage, MemoryPercentage).'

targetScope = 'resourceGroup'

import { appServiceConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('App Service target configuration and threshold overrides.')
param config appServiceConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all App Service alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var appName = config.?name ?? last(split(config.siteResourceId, '/'))
var planResourceId = config.?appServicePlanId ?? ''
var http5xxThreshold = config.?http5xxThreshold ?? 10
var responseTimeThresholdSec = config.?responseTimeThresholdSec ?? 5
var planCpuThreshold = config.?planCpuThresholdPercent ?? 85
var planMemoryThreshold = config.?planMemoryThresholdPercent ?? 85

resource http5xxAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (http5xxThreshold > 0) {
  name: '${namePrefix}-app-${appName}-http-5xx'
  location: 'global'
  tags: tags
  properties: {
    description: 'App Service ${appName} returned at least ${http5xxThreshold} HTTP 5xx responses over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.siteResourceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AppServiceHttp5xx'
          metricNamespace: 'Microsoft.Web/sites'
          metricName: 'Http5xx'
          timeAggregation: 'Total'
          operator: 'GreaterThanOrEqual'
          threshold: http5xxThreshold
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

resource responseTimeAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (responseTimeThresholdSec > 0) {
  name: '${namePrefix}-app-${appName}-resp-time'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average HTTP response time for App Service ${appName} exceeded ${responseTimeThresholdSec}s over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.siteResourceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AppServiceHttpResponseTime'
          metricNamespace: 'Microsoft.Web/sites'
          metricName: 'HttpResponseTime'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: responseTimeThresholdSec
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

resource planCpuAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (!empty(planResourceId)) {
  name: '${namePrefix}-asp-${appName}-cpu-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average CPU percentage for the App Service Plan backing ${appName} exceeded ${planCpuThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      planResourceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AppServicePlanCpuHigh'
          metricNamespace: 'Microsoft.Web/serverfarms'
          metricName: 'CpuPercentage'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: planCpuThreshold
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

resource planMemoryAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (!empty(planResourceId)) {
  name: '${namePrefix}-asp-${appName}-mem-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average memory percentage for the App Service Plan backing ${appName} exceeded ${planMemoryThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      planResourceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AppServicePlanMemoryHigh'
          metricNamespace: 'Microsoft.Web/serverfarms'
          metricName: 'MemoryPercentage'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: planMemoryThreshold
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

@description('Resource ID of the HTTP 5xx alert rule, or empty string if disabled.')
output http5xxAlertId string = http5xxThreshold > 0 ? http5xxAlert.id : ''

@description('Resource ID of the HTTP response time alert rule, or empty string if disabled.')
output responseTimeAlertId string = responseTimeThresholdSec > 0 ? responseTimeAlert.id : ''

@description('Resource ID of the App Service Plan CPU alert rule, or empty string if no plan ID was supplied.')
output planCpuAlertId string = !empty(planResourceId) ? planCpuAlert.id : ''

@description('Resource ID of the App Service Plan memory alert rule, or empty string if no plan ID was supplied.')
output planMemoryAlertId string = !empty(planResourceId) ? planMemoryAlert.id : ''
