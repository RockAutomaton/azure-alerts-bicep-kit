metadata name = 'Alert Processing Rule (Maintenance Window)'
metadata description = 'Deploys a recurring weekly Azure Monitor Alert Processing Rule that suppresses notifications (RemoveAllActionGroups) during planned maintenance windows while still recording alerts.'

targetScope = 'resourceGroup'

import { maintenanceWindowConfig, tagsMap } from '../types/alert-types.bicep'

@description('Maintenance window suppression rule configuration.')
param config maintenanceWindowConfig

@description('Tags applied to the Alert Processing Rule.')
param tags tagsMap = {}

var resolvedScopes = config.?scopes ?? [
  resourceGroup().id
]
var resolvedDescription = config.?description ?? 'Suppress alert notifications during scheduled weekly maintenance window (${config.startTime}-${config.endTime} ${config.?timeZone ?? 'UTC'}).'

resource suppressionRule 'Microsoft.AlertsManagement/actionRules@2021-08-08' = {
  name: config.name
  location: 'global'
  tags: tags
  properties: {
    description: resolvedDescription
    enabled: config.?enabled ?? true
    scopes: resolvedScopes
    actions: [
      {
        actionType: 'RemoveAllActionGroups'
      }
    ]
    schedule: {
      timeZone: config.?timeZone ?? 'UTC'
      recurrences: [
        {
          recurrenceType: 'Weekly'
          daysOfWeek: config.daysOfWeek
          startTime: config.startTime
          endTime: config.endTime
        }
      ]
    }
  }
}

@description('Resource ID of the deployed Alert Processing Rule.')
output id string = suppressionRule.id

@description('Name of the deployed Alert Processing Rule.')
output name string = suppressionRule.name
