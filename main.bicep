metadata name = 'Azure Monitor Alerts Kit'
metadata description = 'Modular, AMBA-aligned Azure Monitor alerting orchestrator deploying Action Groups and opt-in alert packs for common Azure workloads.'

targetScope = 'resourceGroup'

import {
  tagsMap
  webhookReceiverConfig
  smsReceiverConfig
  armRoleReceiverConfig
  containerAppTargetConfig
  serviceBusConfig
  logAnalyticsIngestionConfig
  appServiceConfig
  sqlDatabaseConfig
  postgresFlexibleConfig
  storageAccountConfig
  keyVaultConfig
  cosmosDbConfig
  aksClusterConfig
  healthAlertsConfig
  appGatewayConfig
  redisCacheConfig
  virtualMachineConfig
  maintenanceWindowConfig
  workbookConfig
  containerAppAlertsOutput
  serviceBusAlertsOutput
  logAnalyticsAlertsOutput
  appServiceAlertsOutput
  sqlDatabaseAlertsOutput
  postgresFlexibleAlertsOutput
  storageAccountAlertsOutput
  keyVaultAlertsOutput
  cosmosDbAlertsOutput
  aksAlertsOutput
  healthAlertsOutput
  appGatewayAlertsOutput
  redisCacheAlertsOutput
  virtualMachineAlertsOutput
  maintenanceWindowOutput
} from './types/alert-types.bicep'

@description('Workload identifier used in alert rule and Action Group names.')
@minLength(2)
@maxLength(24)
param workloadName string

@description('Deployment environment label (for example: dev, staging, uat, prod).')
@minLength(2)
@maxLength(12)
param environment string = 'prod'

@description('Default Azure region for regional alert resources (scheduledQueryRules). Defaults to the target resource group location.')
param location string = resourceGroup().location

@description('Master switch to enable or disable all deployed alert rules.')
param alertsEnabled bool = true

@description('Additional tags merged with standard kit tags.')
param tags tagsMap = {}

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

@description('Container Apps to monitor. Omit or pass [] to skip.')
param containerApps containerAppTargetConfig[] = []

@description('Service Bus namespaces to monitor for DLQ depth, server errors, and throttling. Omit or pass [] to skip.')
param serviceBusNamespaces serviceBusConfig[] = []

@description('Log Analytics workspaces to monitor for billable ingestion spikes and daily caps. Omit or pass [] to skip.')
param logAnalyticsWorkspaces logAnalyticsIngestionConfig[] = []

@description('App Service sites (and optional App Service Plans) to monitor. Omit or pass [] to skip.')
param appServices appServiceConfig[] = []

@description('Azure SQL Databases to monitor. Omit or pass [] to skip.')
param sqlDatabases sqlDatabaseConfig[] = []

@description('Azure Database for PostgreSQL Flexible Servers to monitor. Omit or pass [] to skip.')
param postgresFlexibleServers postgresFlexibleConfig[] = []

@description('Azure Storage accounts to monitor. Omit or pass [] to skip.')
param storageAccounts storageAccountConfig[] = []

@description('Azure Key Vaults to monitor. Omit or pass [] to skip.')
param keyVaults keyVaultConfig[] = []

@description('Azure Cosmos DB accounts to monitor. Omit or pass [] to skip.')
param cosmosDbAccounts cosmosDbConfig[] = []

@description('Azure Kubernetes Service (AKS) clusters to monitor. Omit or pass [] to skip.')
param aksClusters aksClusterConfig[] = []

@description('Optional Service Health and Resource Health Activity Log alerts.')
param healthAlerts healthAlertsConfig = {}

@description('Azure Application Gateways to monitor. Omit or pass [] to skip.')
param applicationGateways appGatewayConfig[] = []

@description('Azure Cache for Redis instances to monitor. Omit or pass [] to skip.')
param redisCaches redisCacheConfig[] = []

@description('Azure Virtual Machines to monitor. Omit or pass [] to skip.')
param virtualMachines virtualMachineConfig[] = []

@description('Optional recurring weekly Alert Processing Rules for planned maintenance notification suppression.')
param maintenanceWindows maintenanceWindowConfig[] = []

@description('Optional shared Azure Monitor Workbook for active alert triage and Log Analytics ingestion visibility.')
param workbook workbookConfig = {}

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

// Keep shortPrefix <= 8 chars so appending 'crit'/'warn' always stays <= 12 chars without collisions.
var shortPrefix = take(replace(replace(workloadName, '-', ''), '_', ''), 8)
var criticalShortName = '${shortPrefix}crit'
var warningShortName = '${shortPrefix}warn'

var deployHealthAlerts = (healthAlerts.?serviceHealthEnabled ?? false) || (healthAlerts.?resourceHealthEnabled ?? false)
var deployWorkbook = workbook.?enabled ?? false
var workbookSourceId = workbook.?sourceResourceId ?? (!empty(logAnalyticsWorkspaces)
  ? logAnalyticsWorkspaces[0].workspaceId
  : 'azure monitor')
var workbookLocation = workbook.?location ?? location

module criticalActionGroup './modules/action-group.bicep' = if (createCriticalActionGroup) {
  name: take('${namePrefix}-ag-critical', 64)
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
  name: take('${namePrefix}-ag-warning', 64)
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
  ? criticalActionGroup!.outputs.id
  : existingCriticalActionGroupId

var resolvedWarningActionGroupId = !empty(existingWarningActionGroupId)
  ? existingWarningActionGroupId
  : (createWarningActionGroup ? warningActionGroup!.outputs.id : resolvedCriticalActionGroupId)

module containerAppAlertModules './modules/container-apps-alerts.bicep' = [
  for (app, i) in containerApps: {
    name: take('${namePrefix}-ca-alerts-${i}', 64)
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
    name: take('${namePrefix}-sb-alerts-${i}', 64)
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
    name: take('${namePrefix}-law-alerts-${i}', 64)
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

module appServiceAlertModules './modules/app-service-alerts.bicep' = [
  for (site, i) in appServices: {
    name: take('${namePrefix}-app-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: site
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module sqlDatabaseAlertModules './modules/sql-database-alerts.bicep' = [
  for (db, i) in sqlDatabases: {
    name: take('${namePrefix}-sql-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: db
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module postgresAlertModules './modules/postgresql-flexible-alerts.bicep' = [
  for (pg, i) in postgresFlexibleServers: {
    name: take('${namePrefix}-pg-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: pg
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module storageAlertModules './modules/storage-account-alerts.bicep' = [
  for (st, i) in storageAccounts: {
    name: take('${namePrefix}-st-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: st
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module keyVaultAlertModules './modules/key-vault-alerts.bicep' = [
  for (kv, i) in keyVaults: {
    name: take('${namePrefix}-kv-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: kv
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module cosmosAlertModules './modules/cosmos-db-alerts.bicep' = [
  for (cosmos, i) in cosmosDbAccounts: {
    name: take('${namePrefix}-cosmos-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: cosmos
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module aksAlertModules './modules/aks-alerts.bicep' = [
  for (aks, i) in aksClusters: {
    name: take('${namePrefix}-aks-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: aks
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module healthAlertModule './modules/activity-log-health-alerts.bicep' = if (deployHealthAlerts) {
  name: take('${namePrefix}-health-alerts', 64)
  params: {
    namePrefix: namePrefix
    config: healthAlerts
    criticalActionGroupId: resolvedCriticalActionGroupId
    enabled: alertsEnabled
    tags: mergedTags
  }
}

module appGatewayAlertModules './modules/app-gateway-alerts.bicep' = [
  for (agw, i) in applicationGateways: {
    name: take('${namePrefix}-agw-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: agw
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module redisAlertModules './modules/redis-cache-alerts.bicep' = [
  for (redis, i) in redisCaches: {
    name: take('${namePrefix}-redis-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: redis
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module virtualMachineAlertModules './modules/virtual-machine-alerts.bicep' = [
  for (vm, i) in virtualMachines: {
    name: take('${namePrefix}-vm-alerts-${i}', 64)
    params: {
      namePrefix: namePrefix
      config: vm
      criticalActionGroupId: resolvedCriticalActionGroupId
      warningActionGroupId: resolvedWarningActionGroupId
      enabled: alertsEnabled
      tags: mergedTags
    }
  }
]

module maintenanceWindowModules './modules/alert-processing-rule.bicep' = [
  for (window, i) in maintenanceWindows: {
    name: take('${namePrefix}-maint-rule-${i}', 64)
    params: {
      config: window
      tags: mergedTags
    }
  }
]

module alertsWorkbookModule './modules/alerts-workbook.bicep' = if (deployWorkbook) {
  name: take('${namePrefix}-alerts-workbook', 64)
  params: {
    namePrefix: namePrefix
    location: workbookLocation
    displayName: workbook.?displayName ?? '${namePrefix} Alerts Overview'
    sourceResourceId: workbookSourceId
    tags: mergedTags
  }
}

@description('Resource ID of the Action Group receiving Sev 1 (critical) alerts.')
output criticalActionGroupId string = resolvedCriticalActionGroupId

@description('Resource ID of the Action Group receiving Sev 2 (warning) alerts.')
output warningActionGroupId string = resolvedWarningActionGroupId

@description('Deployed Container App alert rule IDs.')
output containerAppAlerts containerAppAlertsOutput[] = [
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
output serviceBusAlerts serviceBusAlertsOutput[] = [
  for (sb, i) in serviceBusNamespaces: {
    name: sb.?name ?? last(split(sb.namespaceId, '/'))
    dlqWarningAlertId: serviceBusAlertModules[i].outputs.dlqWarningAlertId
    dlqCriticalAlertId: serviceBusAlertModules[i].outputs.dlqCriticalAlertId
    serverErrorsAlertId: serviceBusAlertModules[i].outputs.serverErrorsAlertId
    throttledRequestsAlertId: serviceBusAlertModules[i].outputs.throttledRequestsAlertId
  }
]

@description('Deployed Log Analytics ingestion alert rule IDs.')
output logAnalyticsAlerts logAnalyticsAlertsOutput[] = [
  for (law, i) in logAnalyticsWorkspaces: {
    name: law.?name ?? last(split(law.workspaceId, '/'))
    ingestionSpikeAlertId: logAnalyticsAlertModules[i].outputs.ingestionSpikeAlertId
    dailyCapAlertId: logAnalyticsAlertModules[i].outputs.dailyCapAlertId
  }
]

@description('Deployed App Service and App Service Plan alert rule IDs.')
output appServiceAlerts appServiceAlertsOutput[] = [
  for (site, i) in appServices: {
    name: site.?name ?? last(split(site.siteResourceId, '/'))
    http5xxAlertId: appServiceAlertModules[i].outputs.http5xxAlertId
    responseTimeAlertId: appServiceAlertModules[i].outputs.responseTimeAlertId
    planCpuAlertId: appServiceAlertModules[i].outputs.planCpuAlertId
    planMemoryAlertId: appServiceAlertModules[i].outputs.planMemoryAlertId
  }
]

@description('Deployed Azure SQL Database alert rule IDs.')
output sqlDatabaseAlerts sqlDatabaseAlertsOutput[] = [
  for (db, i) in sqlDatabases: {
    name: db.?name ?? last(split(db.databaseId, '/'))
    cpuAlertId: sqlDatabaseAlertModules[i].outputs.cpuAlertId
    dtuAlertId: sqlDatabaseAlertModules[i].outputs.dtuAlertId
    storageAlertId: sqlDatabaseAlertModules[i].outputs.storageAlertId
    deadlockAlertId: sqlDatabaseAlertModules[i].outputs.deadlockAlertId
    failedConnectionsAlertId: sqlDatabaseAlertModules[i].outputs.failedConnectionsAlertId
  }
]

@description('Deployed PostgreSQL Flexible Server alert rule IDs.')
output postgresFlexibleAlerts postgresFlexibleAlertsOutput[] = [
  for (pg, i) in postgresFlexibleServers: {
    name: pg.?name ?? last(split(pg.serverId, '/'))
    cpuAlertId: postgresAlertModules[i].outputs.cpuAlertId
    memoryAlertId: postgresAlertModules[i].outputs.memoryAlertId
    storageAlertId: postgresAlertModules[i].outputs.storageAlertId
    iopsAlertId: postgresAlertModules[i].outputs.iopsAlertId
    activeConnectionsAlertId: postgresAlertModules[i].outputs.activeConnectionsAlertId
  }
]

@description('Deployed Storage Account alert rule IDs.')
output storageAccountAlerts storageAccountAlertsOutput[] = [
  for (st, i) in storageAccounts: {
    name: st.?name ?? last(split(st.storageAccountId, '/'))
    availabilityAlertId: storageAlertModules[i].outputs.availabilityAlertId
    latencyAlertId: storageAlertModules[i].outputs.latencyAlertId
    transactionErrorsAlertId: storageAlertModules[i].outputs.transactionErrorsAlertId
  }
]

@description('Deployed Key Vault alert rule IDs.')
output keyVaultAlerts keyVaultAlertsOutput[] = [
  for (kv, i) in keyVaults: {
    name: kv.?name ?? last(split(kv.vaultId, '/'))
    availabilityAlertId: keyVaultAlertModules[i].outputs.availabilityAlertId
    saturationAlertId: keyVaultAlertModules[i].outputs.saturationAlertId
    latencyAlertId: keyVaultAlertModules[i].outputs.latencyAlertId
  }
]

@description('Deployed Cosmos DB alert rule IDs.')
output cosmosDbAlerts cosmosDbAlertsOutput[] = [
  for (cosmos, i) in cosmosDbAccounts: {
    name: cosmos.?name ?? last(split(cosmos.accountId, '/'))
    normalizedRuAlertId: cosmosAlertModules[i].outputs.normalizedRuAlertId
    throttled429AlertId: cosmosAlertModules[i].outputs.throttled429AlertId
    serverLatencyAlertId: cosmosAlertModules[i].outputs.serverLatencyAlertId
  }
]

@description('Deployed AKS managed cluster alert rule IDs.')
output aksAlerts aksAlertsOutput[] = [
  for (aks, i) in aksClusters: {
    name: aks.?name ?? last(split(aks.clusterId, '/'))
    nodeCpuAlertId: aksAlertModules[i].outputs.nodeCpuAlertId
    nodeMemoryAlertId: aksAlertModules[i].outputs.nodeMemoryAlertId
    nodeDiskAlertId: aksAlertModules[i].outputs.nodeDiskAlertId
    unhealthyPodsAlertId: aksAlertModules[i].outputs.unhealthyPodsAlertId
  }
]

@description('Deployed Service Health and Resource Health Activity Log alert rule IDs.')
output healthAlertIds healthAlertsOutput = {
  serviceHealthAlertId: deployHealthAlerts ? healthAlertModule!.outputs.serviceHealthAlertId : ''
  resourceHealthAlertId: deployHealthAlerts ? healthAlertModule!.outputs.resourceHealthAlertId : ''
}

@description('Deployed Application Gateway alert rule IDs.')
output appGatewayAlerts appGatewayAlertsOutput[] = [
  for (agw, i) in applicationGateways: {
    name: agw.?name ?? last(split(agw.gatewayId, '/'))
    unhealthyHostsAlertId: appGatewayAlertModules[i].outputs.unhealthyHostsAlertId
    http5xxAlertId: appGatewayAlertModules[i].outputs.http5xxAlertId
    failedRequestsAlertId: appGatewayAlertModules[i].outputs.failedRequestsAlertId
  }
]

@description('Deployed Azure Cache for Redis alert rule IDs.')
output redisCacheAlerts redisCacheAlertsOutput[] = [
  for (redis, i) in redisCaches: {
    name: redis.?name ?? last(split(redis.cacheId, '/'))
    usedMemoryAlertId: redisAlertModules[i].outputs.usedMemoryAlertId
    serverLoadAlertId: redisAlertModules[i].outputs.serverLoadAlertId
    connectedClientsAlertId: redisAlertModules[i].outputs.connectedClientsAlertId
  }
]

@description('Deployed Virtual Machine alert rule IDs.')
output virtualMachineAlerts virtualMachineAlertsOutput[] = [
  for (vm, i) in virtualMachines: {
    name: vm.?name ?? last(split(vm.vmId, '/'))
    cpuAlertId: virtualMachineAlertModules[i].outputs.cpuAlertId
    availableMemoryAlertId: virtualMachineAlertModules[i].outputs.availableMemoryAlertId
    osDiskQueueAlertId: virtualMachineAlertModules[i].outputs.osDiskQueueAlertId
  }
]

@description('Deployed maintenance window Alert Processing Rule IDs.')
output maintenanceWindowRules maintenanceWindowOutput[] = [
  for (window, i) in maintenanceWindows: {
    name: maintenanceWindowModules[i].outputs.name
    id: maintenanceWindowModules[i].outputs.id
  }
]

@description('Resource ID of the deployed Azure Monitor Workbook, or empty string if disabled.')
output workbookId string = deployWorkbook ? alertsWorkbookModule!.outputs.id : ''
