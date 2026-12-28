targetScope = 'resourceGroup'

import {
  webhookReceiverConfig
  smsReceiverConfig
  armRoleReceiverConfig
  containerAppTargetConfig
  serviceBusConfig
  logAnalyticsIngestionConfig
} from './types/alert-types.bicep'

@description('Workload identifier used in alert rule and Action Group names.')
@minLength(2)
@maxLength(24)
param workloadName string

@description('Deployment environment name.')
@allowed([
  'dev'
  'staging'
  'prod'
])
param environment string = 'prod'

@description('Default Azure region for regional alert resources (scheduledQueryRules). Defaults to the target resource group location.')
param location string = resourceGroup().location

@description('Master switch to enable or disable all deployed alert rules.')
param alertsEnabled bool = true

@description('Additional tags merged with standard kit tags.')
param tags object = {}

@description('Email addresses notified on Sev 1 (critical) alerts when creating the critical Action Group.')
param criticalEmailAddresses string[] = []

@description('Email addresses notified on Sev 2 (warning) alerts. When empty (along with warningWebhookReceivers), warnings route to the critical Action Group.')
param warningEmailAddresses string[] = []

@description('Webhook receivers notified on Sev 1 (critical) alerts when creating the critical Action Group.')
param criticalWebhookReceivers webhookReceiverConfig[] = []

@description('Webhook receivers notified on Sev 2 (warning) alerts.')
param warningWebhookReceivers webhookReceiverConfig[] = []

@description('SMS receivers notified on Sev 1 (critical) alerts when creating the critical Action Group.')
param criticalSmsReceivers smsReceiverConfig[] = []

@description('Azure RBAC role receivers attached to created Action Groups.')
param armRoleReceivers armRoleReceiverConfig[] = []

@description('Existing Action Group resource ID to reuse for Sev 1 (critical) alerts instead of creating a new one.')
param existingCriticalActionGroupId string = ''

@description('Existing Action Group resource ID to reuse for Sev 2 (warning) alerts instead of creating a new one.')
param existingWarningActionGroupId string = ''

@description('Container Apps to monitor. Omit or pass [] to skip Container App alerts.')
param containerApps containerAppTargetConfig[] = []

@description('Service Bus namespaces to monitor for DLQ depth, server errors, and throttling. Omit or pass [] to skip.')
param serviceBusNamespaces serviceBusConfig[] = []

@description('Log Analytics workspaces to monitor for billable ingestion spikes and daily caps. Omit or pass [] to skip.')
param logAnalyticsWorkspaces logAnalyticsIngestionConfig[] = []

var namePrefix = '${workloadName}-${environment}'
var mergedTags = union(
  {
    managedBy: 'azure-alerts-bicep-kit'
    workload: workloadName
    environment: environment
  },
  tags
)

var createCriticalActionGroup = empty(existingCriticalActionGroupId)
var hasDistinctWarningReceivers = !empty(warningEmailAddresses) || !empty(warningWebhookReceivers)
var createWarningActionGroup = empty(existingWarningActionGroupId) && hasDistinctWarningReceivers

var criticalShortName = take('${replace(workloadName, '-', '')}crit', 12)
var warningShortName = take('${replace(workloadName, '-', '')}warn', 12)

module criticalActionGroup './modules/action-group.bicep' = if (createCriticalActionGroup) {
  name: '${namePrefix}-ag-critical'
  params: {
    name: '${namePrefix}-ag-critical'
    groupShortName: criticalShortName
    emailReceivers: [
      for (email, i) in criticalEmailAddresses: {
        name: 'crit-email-${i}'
        emailAddress: email
      }
    ]
    webhookReceivers: criticalWebhookReceivers
    smsReceivers: criticalSmsReceivers
    armRoleReceivers: armRoleReceivers
    tags: mergedTags
  }
}

module warningActionGroup './modules/action-group.bicep' = if (createWarningActionGroup) {
  name: '${namePrefix}-ag-warning'
  params: {
    name: '${namePrefix}-ag-warning'
    groupShortName: warningShortName
    emailReceivers: [
      for (email, i) in warningEmailAddresses: {
        name: 'warn-email-${i}'
        emailAddress: email
      }
    ]
    webhookReceivers: warningWebhookReceivers
    armRoleReceivers: armRoleReceivers
    tags: mergedTags
  }
}

var resolvedCriticalActionGroupId = createCriticalActionGroup
  ? criticalActionGroup.outputs.id
  : existingCriticalActionGroupId

var resolvedWarningActionGroupId = !empty(existingWarningActionGroupId)
  ? existingWarningActionGroupId
  : (createWarningActionGroup ? warningActionGroup.outputs.id : resolvedCriticalActionGroupId)

module containerAppAlertModules './modules/container-apps-alerts.bicep' = [
  for (app, i) in containerApps: {
    name: '${namePrefix}-ca-alerts-${i}'
    params: {
      namePrefix: namePrefix
      target: app
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module serviceBusAlertModules './modules/service-bus-dlq-alerts.bicep' = [
  for (sb, i) in serviceBusNamespaces: {
    name: '${namePrefix}-sb-alerts-${i}'
    params: {
      namePrefix: namePrefix
      config: sb
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module logAnalyticsAlertModules './modules/log-analytics-ingestion-alerts.bicep' = [
  for (law, i) in logAnalyticsWorkspaces: {
    name: '${namePrefix}-law-alerts-${i}'
    params: {
      namePrefix: namePrefix
      defaultLocation: location
      config: law
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

@description('Resource ID of the Action Group receiving Sev 1 (critical) alerts.')
output criticalActionGroupId string = resolvedCriticalActionGroupId

@description('Resource ID of the Action Group receiving Sev 2 (warning) alerts.')
output warningActionGroupId string = resolvedWarningActionGroupId

@description('Deployed Container App alert rule IDs.')
output containerAppAlerts array = [
  for (app, i) in containerApps: {
    name: app.?name ?? last(split(app.resourceId, '/'))
    cpuAlertId: containerAppAlertModules[i].outputs.cpuAlertId
    memoryAlertId: containerAppAlertModules[i].outputs.memoryAlertId
    restartAlertId: containerAppAlertModules[i].outputs.restartAlertId
    http5xxAlertId: containerAppAlertModules[i].outputs.http5xxAlertId
    minReplicasAlertId: containerAppAlertModules[i].outputs.minReplicasAlertId
  }
]

@description('Deployed Service Bus alert rule IDs.')
output serviceBusAlerts array = [
  for (sb, i) in serviceBusNamespaces: {
    name: sb.?name ?? last(split(sb.namespaceId, '/'))
    dlqWarningAlertId: serviceBusAlertModules[i].outputs.dlqWarningAlertId
    dlqCriticalAlertId: serviceBusAlertModules[i].outputs.dlqCriticalAlertId
    serverErrorsAlertId: serviceBusAlertModules[i].outputs.serverErrorsAlertId
    throttledRequestsAlertId: serviceBusAlertModules[i].outputs.throttledRequestsAlertId
  }
]

@description('Deployed Log Analytics ingestion alert rule IDs.')
output logAnalyticsAlerts array = [
  for (law, i) in logAnalyticsWorkspaces: {
    name: law.?name ?? last(split(law.workspaceId, '/'))
    ingestionSpikeAlertId: logAnalyticsAlertModules[i].outputs.ingestionSpikeAlertId
    dailyCapAlertId: logAnalyticsAlertModules[i].outputs.dailyCapAlertId
  }
]
