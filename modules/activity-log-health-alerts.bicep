metadata name = 'Activity Log Service and Resource Health Alerts'
metadata description = 'Deploys subscription-scoped Service Health and scoped Resource Health Activity Log alerts using Microsoft.Insights/activityLogAlerts@2020-10-01.'

targetScope = 'resourceGroup'

import { healthAlertsConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Service Health and Resource Health alert configuration.')
param config healthAlertsConfig

@description('Action Group resource ID notified for Service Health and Resource Health events.')
param criticalActionGroupId string

@description('Enable or disable deployed health alert rules.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var serviceHealthEnabled = config.?serviceHealthEnabled ?? false
var resourceHealthEnabled = config.?resourceHealthEnabled ?? false
var resourceHealthScopeId = config.?resourceHealthScopeId ?? resourceGroup().id

resource serviceHealthAlert 'Microsoft.Insights/activityLogAlerts@2020-10-01' = if (serviceHealthEnabled) {
  name: '${namePrefix}-health-service'
  location: 'global'
  tags: tags
  properties: {
    description: 'Notifies on Azure Service Health incidents, planned maintenance, and action-required advisories for the subscription.'
    enabled: enabled
    scopes: [
      subscription().id
    ]
    condition: {
      allOf: [
        {
          field: 'category'
          equals: 'ServiceHealth'
        }
        {
          anyOf: [
            {
              field: 'properties.incidentType'
              equals: 'Incident'
            }
            {
              field: 'properties.incidentType'
              equals: 'Maintenance'
            }
            {
              field: 'properties.incidentType'
              equals: 'ActionRequired'
            }
          ]
        }
      ]
    }
    actions: {
      actionGroups: [
        {
          actionGroupId: criticalActionGroupId
        }
      ]
    }
  }
}

resource resourceHealthAlert 'Microsoft.Insights/activityLogAlerts@2020-10-01' = if (resourceHealthEnabled) {
  name: '${namePrefix}-health-resource'
  location: 'global'
  tags: tags
  properties: {
    description: 'Notifies when resources in the configured scope transition to Unavailable or Degraded health status.'
    enabled: enabled
    scopes: [
      resourceHealthScopeId
    ]
    condition: {
      allOf: [
        {
          field: 'category'
          equals: 'ResourceHealth'
        }
        {
          anyOf: [
            {
              field: 'properties.currentHealthStatus'
              equals: 'Unavailable'
            }
            {
              field: 'properties.currentHealthStatus'
              equals: 'Degraded'
            }
          ]
        }
      ]
    }
    actions: {
      actionGroups: [
        {
          actionGroupId: criticalActionGroupId
        }
      ]
    }
  }
}

@description('Resource ID of the Service Health Activity Log alert rule, or empty string if disabled.')
output serviceHealthAlertId string = serviceHealthEnabled ? serviceHealthAlert.id : ''

@description('Resource ID of the Resource Health Activity Log alert rule, or empty string if disabled.')
output resourceHealthAlertId string = resourceHealthEnabled ? resourceHealthAlert.id : ''
