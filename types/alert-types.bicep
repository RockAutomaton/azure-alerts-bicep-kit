metadata name = 'Shared Alert Types'
metadata description = 'Exported user-defined Bicep types for Action Groups, alert target configurations, tags, and strongly typed module outputs.'

@export()
@description('Key-value map of Azure resource tags.')
type tagsMap = {
  *: string
}

// ---------------------------------------------------------------------------
// Action Group receiver types
// ---------------------------------------------------------------------------

@export()
@description('Email receiver configuration for an Azure Monitor Action Group.')
type emailReceiverConfig = {
  @minLength(1)
  @description('Unique receiver display name within the Action Group.')
  name: string
  @minLength(1)
  @description('Destination email address.')
  emailAddress: string
  @description('Use the Azure Monitor Common Alert Schema. Defaults to true.')
  useCommonAlertSchema: bool?
}

@export()
@description('Webhook receiver configuration for an Azure Monitor Action Group. Prefer useAadAuth: true over embedding secrets in serviceUri.')
type webhookReceiverConfig = {
  @minLength(1)
  @description('Unique receiver display name within the Action Group.')
  name: string
  @minLength(1)
  @description('HTTPS endpoint URI that receives alert payloads.')
  serviceUri: string
  @description('Use the Azure Monitor Common Alert Schema. Defaults to true.')
  useCommonAlertSchema: bool?
  @description('Enable Microsoft Entra ID (Azure AD) authentication for the webhook. Defaults to false.')
  useAadAuth: bool?
  @description('Microsoft Entra ID service principal object ID (required when useAadAuth is true).')
  objectId: string?
  @description('Microsoft Entra ID application identifier URI (required when useAadAuth is true).')
  identifierUri: string?
  @description('Microsoft Entra ID tenant ID (required when useAadAuth is true).')
  tenantId: string?
}

@export()
@description('SMS receiver configuration for an Azure Monitor Action Group.')
type smsReceiverConfig = {
  @minLength(1)
  @description('Unique receiver display name within the Action Group.')
  name: string
  @minLength(1)
  @description('Country calling code without leading "+" (for example, "1").')
  countryCode: string
  @minLength(1)
  @description('Destination phone number digits only.')
  phoneNumber: string
}

@export()
@description('Azure RBAC role receiver configuration for an Azure Monitor Action Group.')
type armRoleReceiverConfig = {
  @minLength(1)
  @description('Unique receiver display name within the Action Group.')
  name: string
  @minLength(1)
  @description('Built-in or custom ARM role definition ID (GUID).')
  roleId: string
  @description('Use the Azure Monitor Common Alert Schema. Defaults to true.')
  useCommonAlertSchema: bool?
}

// ---------------------------------------------------------------------------
// Alert target configuration types
// ---------------------------------------------------------------------------

@export()
@description('Target Azure Container App and optional alert threshold overrides.')
type containerAppTargetConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Container App.')
  resourceId: string
  @description('Optional short name used in alert rule names. Defaults to the resource name parsed from resourceId.')
  name: string?
  @minValue(1)
  @maxValue(100)
  @description('Average CPU percentage threshold over 5 minutes (Sev 2). Defaults to 85.')
  cpuThresholdPercent: int?
  @minValue(1)
  @maxValue(100)
  @description('Average memory percentage threshold over 5 minutes (Sev 2). Defaults to 85.')
  memoryThresholdPercent: int?
  @minValue(1)
  @description('Total container restart count threshold over 15 minutes (Sev 1). Defaults to 3.')
  restartCountThreshold: int?
  @minValue(0)
  @description('Total HTTP 5xx request count threshold over 5 minutes (Sev 1). Defaults to 10; set to 0 to disable for non-HTTP workers.')
  http5xxThreshold: int?
  @minValue(0)
  @description('Minimum average running replicas over 5 minutes (Sev 1). Defaults to 0 (disabled for scale-to-zero apps); set >= 1 to enable.')
  minReplicasThreshold: int?
}

@export()
@description('Target Azure Service Bus namespace and optional alert threshold overrides.')
type serviceBusConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Service Bus namespace.')
  namespaceId: string
  @description('Optional short name used in alert rule names. Defaults to the resource name parsed from namespaceId.')
  name: string?
  @minValue(1)
  @description('Warning threshold for maximum dead-lettered messages per entity over 5 minutes (Sev 2). Defaults to 1.')
  dlqWarningThreshold: int?
  @minValue(1)
  @description('Critical threshold for maximum dead-lettered messages per entity over 5 minutes (Sev 1). Defaults to 50.')
  dlqCriticalThreshold: int?
  @description('Queue or topic EntityName filter values for dimension splitting. Defaults to ["*"] (all entities).')
  entityNames: string[]?
  @minValue(0)
  @description('Total Service Bus server errors over 5 minutes (Sev 1). Defaults to 5; set to 0 to disable.')
  serverErrorsThreshold: int?
  @minValue(0)
  @description('Total Service Bus throttled requests over 15 minutes (Sev 2). Defaults to 20; set to 0 to disable.')
  throttledRequestsThreshold: int?
}

@export()
@description('Target Log Analytics workspace and optional ingestion alert threshold overrides.')
type logAnalyticsIngestionConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Log Analytics workspace.')
  workspaceId: string
  @description('Azure region of the Log Analytics workspace. scheduledQueryRules must match this region; defaults to resourceGroup().location.')
  workspaceLocation: string?
  @description('Optional short name used in alert rule names. Defaults to the resource name parsed from workspaceId.')
  name: string?
  @minValue(1)
  @description('Multiplier over the preceding 47-hour rolling hourly average per billable DataType. Defaults to 3.')
  spikeMultiplier: int?
  @minValue(1)
  @description('Minimum billable ingestion (MB/hr) required before the spike alert can fire, suppressing low-volume noise. Defaults to 1024.')
  minSpikeHourlyMb: int?
  @minValue(0)
  @description('Hard 24-hour billable ingestion cap in GB (Sev 1 FinOps guardrail). Defaults to 25; set to 0 to disable.')
  dailyCapGb: int?
  @description('Skip KQL schema validation at deployment time so rules deploy cleanly on fresh workspaces. Defaults to true.')
  skipQueryValidation: bool?
}

@export()
@description('Target Azure App Service (Web App / Function App) and optional App Service Plan alert threshold overrides.')
type appServiceConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the App Service site (Microsoft.Web/sites).')
  siteResourceId: string
  @description('Optional full Azure resource ID of the App Service Plan (Microsoft.Web/serverfarms) for CPU and memory alerts.')
  appServicePlanId: string?
  @description('Optional short name used in alert rule names. Defaults to the site name parsed from siteResourceId.')
  name: string?
  @minValue(0)
  @description('Total HTTP 5xx responses over 5 minutes (Sev 1). Defaults to 10; set to 0 to disable.')
  http5xxThreshold: int?
  @minValue(0)
  @description('Average HTTP response time threshold in seconds over 5 minutes (Sev 2). Defaults to 5; set to 0 to disable.')
  responseTimeThresholdSec: int?
  @minValue(1)
  @maxValue(100)
  @description('Average App Service Plan CPU percentage threshold over 5 minutes (Sev 2). Defaults to 85.')
  planCpuThresholdPercent: int?
  @minValue(1)
  @maxValue(100)
  @description('Average App Service Plan memory percentage threshold over 5 minutes (Sev 2). Defaults to 85.')
  planMemoryThresholdPercent: int?
}

@export()
@description('Target Azure SQL Database and optional alert threshold overrides.')
type sqlDatabaseConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Azure SQL Database (Microsoft.Sql/servers/databases).')
  databaseId: string
  @description('Optional short name used in alert rule names. Defaults to the database name parsed from databaseId.')
  name: string?
  @minValue(0)
  @maxValue(100)
  @description('Average vCore CPU percentage threshold over 5 minutes (Sev 2). Defaults to 85; set to 0 to disable for DTU-only databases.')
  cpuThresholdPercent: int?
  @minValue(0)
  @maxValue(100)
  @description('Average DTU consumption percentage threshold over 5 minutes (Sev 2). Defaults to 0 (disabled); set 1-100 for DTU databases.')
  dtuThresholdPercent: int?
  @minValue(0)
  @maxValue(100)
  @description('Maximum storage percentage threshold over 15 minutes (Sev 1). Defaults to 85; set to 0 to disable for Hyperscale.')
  storageThresholdPercent: int?
  @minValue(0)
  @description('Total deadlock count threshold over 5 minutes (Sev 2). Defaults to 1; set to 0 to disable.')
  deadlockThreshold: int?
  @minValue(0)
  @description('Total failed system connection count threshold over 5 minutes (Sev 1). Defaults to 5; set to 0 to disable.')
  failedConnectionsThreshold: int?
}

@export()
@description('Target Azure Database for PostgreSQL Flexible Server and optional alert threshold overrides.')
type postgresFlexibleConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the PostgreSQL Flexible Server.')
  serverId: string
  @description('Optional short name used in alert rule names. Defaults to the server name parsed from serverId.')
  name: string?
  @minValue(1)
  @maxValue(100)
  @description('Average CPU percentage threshold over 5 minutes (Sev 2). Defaults to 85.')
  cpuThresholdPercent: int?
  @minValue(1)
  @maxValue(100)
  @description('Average memory percentage threshold over 5 minutes (Sev 2). Defaults to 85.')
  memoryThresholdPercent: int?
  @minValue(1)
  @maxValue(100)
  @description('Maximum storage percentage threshold over 15 minutes (Sev 1). Defaults to 85.')
  storageThresholdPercent: int?
  @minValue(0)
  @maxValue(100)
  @description('Average disk IOPS consumed percentage threshold over 15 minutes (Sev 2). Defaults to 85; set to 0 to disable.')
  iopsThresholdPercent: int?
  @minValue(0)
  @description('Maximum active connections threshold over 5 minutes (Sev 2). Defaults to 0 (disabled because max connections varies by SKU).')
  activeConnectionsThreshold: int?
}

@export()
@description('Target Azure Storage account and optional alert threshold overrides.')
type storageAccountConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Storage Account.')
  storageAccountId: string
  @description('Optional short name used in alert rule names. Defaults to the storage account name parsed from storageAccountId.')
  name: string?
  @minValue(1)
  @maxValue(100)
  @description('Minimum average availability percentage over 5 minutes (Sev 1). Defaults to 99.')
  minAvailabilityPercent: int?
  @minValue(0)
  @description('Average successful end-to-end latency threshold in milliseconds over 15 minutes (Sev 2). Defaults to 1000; set to 0 to disable.')
  e2eLatencyThresholdMs: int?
  @minValue(0)
  @description('Total throttling/server-error transactions over 5 minutes (Sev 1). Defaults to 10; set to 0 to disable.')
  errorTransactionsThreshold: int?
}

@export()
@description('Target Azure Key Vault and optional alert threshold overrides.')
type keyVaultConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Key Vault.')
  vaultId: string
  @description('Optional short name used in alert rule names. Defaults to the vault name parsed from vaultId.')
  name: string?
  @minValue(1)
  @maxValue(100)
  @description('Minimum average vault availability percentage over 5 minutes (Sev 1). Defaults to 99.')
  minAvailabilityPercent: int?
  @minValue(1)
  @maxValue(100)
  @description('Average vault saturation percentage threshold over 5 minutes (Sev 2). Defaults to 75.')
  saturationThresholdPercent: int?
  @minValue(0)
  @description('Average service API latency threshold in milliseconds over 15 minutes (Sev 2). Defaults to 1000; set to 0 to disable.')
  latencyThresholdMs: int?
}

@export()
@description('Target Azure Cosmos DB account and optional alert threshold overrides.')
type cosmosDbConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Cosmos DB account.')
  accountId: string
  @description('Optional short name used in alert rule names. Defaults to the account name parsed from accountId.')
  name: string?
  @minValue(1)
  @maxValue(100)
  @description('Maximum Normalized RU Consumption percentage per collection over 5 minutes (Sev 2). Defaults to 85.')
  normalizedRuThresholdPercent: int?
  @minValue(0)
  @description('Total HTTP 429 throttled requests over 5 minutes (Sev 1). Defaults to 10; set to 0 to disable.')
  throttled429Threshold: int?
  @minValue(0)
  @description('Average server-side latency threshold in milliseconds over 15 minutes (Sev 2). Defaults to 50; set to 0 to disable.')
  serverLatencyThresholdMs: int?
}

@export()
@description('Target Azure Kubernetes Service (AKS) cluster and optional alert threshold overrides.')
type aksClusterConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the AKS managed cluster.')
  clusterId: string
  @description('Optional short name used in alert rule names. Defaults to the cluster name parsed from clusterId.')
  name: string?
  @minValue(1)
  @maxValue(100)
  @description('Average node CPU usage percentage per nodepool over 5 minutes (Sev 2). Defaults to 85.')
  nodeCpuThresholdPercent: int?
  @minValue(1)
  @maxValue(100)
  @description('Average node working-set memory percentage per nodepool over 5 minutes (Sev 2). Defaults to 85.')
  nodeMemoryThresholdPercent: int?
  @minValue(1)
  @maxValue(100)
  @description('Average node disk usage percentage per nodepool over 15 minutes (Sev 1). Defaults to 85.')
  nodeDiskThresholdPercent: int?
  @minValue(0)
  @description('Minimum average count of Failed or Pending pods over 15 minutes (Sev 1). Defaults to 1; set to 0 to disable.')
  unhealthyPodsThreshold: int?
}

@export()
@description('Subscription Service Health and Resource Health Activity Log alert configuration.')
type healthAlertsConfig = {
  @description('Enable subscription-wide Service Health alerts (Incident, Maintenance, ActionRequired). Defaults to false.')
  serviceHealthEnabled: bool?
  @description('Enable Resource Health alerts (Unavailable, Degraded). Defaults to false.')
  resourceHealthEnabled: bool?
  @description('Optional scope resource ID for Resource Health alerts (for example, subscription or resource group ID). Defaults to resourceGroup().id.')
  resourceHealthScopeId: string?
}

@export()
@description('Target Azure Application Gateway and optional alert threshold overrides.')
type appGatewayConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Application Gateway.')
  gatewayId: string
  @description('Optional short name used in alert rule names. Defaults to the gateway name parsed from gatewayId.')
  name: string?
  @minValue(1)
  @description('Average unhealthy backend host count per pool over 5 minutes (Sev 1). Defaults to 1.')
  unhealthyHostThreshold: int?
  @minValue(0)
  @description('Total HTTP 5xx responses over 5 minutes (Sev 1). Defaults to 10; set to 0 to disable.')
  http5xxThreshold: int?
  @minValue(0)
  @description('Total failed requests per backend pool over 15 minutes (Sev 2). Defaults to 10; set to 0 to disable.')
  failedRequestsThreshold: int?
}

@export()
@description('Target Azure Cache for Redis and optional alert threshold overrides.')
type redisCacheConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Azure Cache for Redis instance.')
  cacheId: string
  @description('Optional short name used in alert rule names. Defaults to the cache name parsed from cacheId.')
  name: string?
  @minValue(1)
  @maxValue(100)
  @description('Average used memory percentage over 5 minutes (Sev 2). Defaults to 85.')
  usedMemoryThresholdPercent: int?
  @minValue(1)
  @maxValue(100)
  @description('Average Redis server load percentage over 5 minutes (Sev 1). Defaults to 80.')
  serverLoadThresholdPercent: int?
  @minValue(0)
  @description('Maximum connected clients over 5 minutes (Sev 2). Defaults to 0 (disabled because limits vary by SKU).')
  connectedClientsThreshold: int?
}

@export()
@description('Target Azure Virtual Machine and optional alert threshold overrides.')
type virtualMachineConfig = {
  @minLength(1)
  @description('Full Azure resource ID of the Virtual Machine.')
  vmId: string
  @description('Optional short name used in alert rule names. Defaults to the VM name parsed from vmId.')
  name: string?
  @minValue(1)
  @maxValue(100)
  @description('Average CPU percentage over 5 minutes (Sev 2). Defaults to 85.')
  cpuThresholdPercent: int?
  @minValue(0)
  @description('Minimum average available memory in MiB over 5 minutes (Sev 1). Defaults to 512; set to 0 to disable.')
  minAvailableMemoryMb: int?
  @minValue(0)
  @description('Average OS disk queue depth over 15 minutes (Sev 2). Defaults to 32; set to 0 to disable.')
  osDiskQueueDepthThreshold: int?
}

@export()
@description('Recurring weekly Alert Processing Rule used to suppress notifications during planned maintenance.')
type maintenanceWindowConfig = {
  @minLength(1)
  @description('Unique resource name of the Alert Processing Rule.')
  name: string
  @description('Optional description explaining the maintenance window.')
  description: string?
  @description('Optional list of Azure resource IDs scoped by the suppression rule. Defaults to [resourceGroup().id].')
  scopes: string[]?
  @description('Time zone identifier for the recurrence schedule (for example, "UTC"). Defaults to "UTC".')
  timeZone: string?
  @description('Days of the week on which notifications are suppressed.')
  daysOfWeek: ('Sunday' | 'Monday' | 'Tuesday' | 'Wednesday' | 'Thursday' | 'Friday' | 'Saturday')[]
  @minLength(8)
  @maxLength(8)
  @description('Recurrence start time in HH:mm:ss format (for example, "01:00:00").')
  startTime: string
  @minLength(8)
  @maxLength(8)
  @description('Recurrence end time in HH:mm:ss format (for example, "05:00:00").')
  endTime: string
  @description('Enable or disable the suppression rule. Defaults to true.')
  enabled: bool?
}

@export()
@description('Optional Azure Monitor Workbook configuration for centralized alert triage and FinOps ingestion visibility.')
type workbookConfig = {
  @description('Enable deployment of the shared Azure Monitor Alerts Overview workbook. Defaults to false.')
  enabled: bool?
  @description('Display name shown in the Azure Monitor Workbooks gallery.')
  displayName: string?
  @description('Optional linked resource ID (for example, Log Analytics workspace). Defaults to the first supplied workspace or "azure monitor".')
  sourceResourceId: string?
  @description('Optional Azure region for the workbook resource. Defaults to the root location parameter.')
  location: string?
}

// ---------------------------------------------------------------------------
// Strongly typed output shapes
// ---------------------------------------------------------------------------

@export()
@description('Alert rule IDs deployed for a Container App.')
type containerAppAlertsOutput = {
  name: string
  cpuAlertId: string
  memoryAlertId: string
  restartAlertId: string
  http5xxAlertId: string
  minReplicasAlertId: string
}

@export()
@description('Alert rule IDs deployed for a Service Bus namespace.')
type serviceBusAlertsOutput = {
  name: string
  dlqWarningAlertId: string
  dlqCriticalAlertId: string
  serverErrorsAlertId: string
  throttledRequestsAlertId: string
}

@export()
@description('Alert rule IDs deployed for a Log Analytics workspace.')
type logAnalyticsAlertsOutput = {
  name: string
  ingestionSpikeAlertId: string
  dailyCapAlertId: string
}

@export()
@description('Alert rule IDs deployed for an App Service site and optional App Service Plan.')
type appServiceAlertsOutput = {
  name: string
  http5xxAlertId: string
  responseTimeAlertId: string
  planCpuAlertId: string
  planMemoryAlertId: string
}

@export()
@description('Alert rule IDs deployed for an Azure SQL Database.')
type sqlDatabaseAlertsOutput = {
  name: string
  cpuAlertId: string
  dtuAlertId: string
  storageAlertId: string
  deadlockAlertId: string
  failedConnectionsAlertId: string
}

@export()
@description('Alert rule IDs deployed for a PostgreSQL Flexible Server.')
type postgresFlexibleAlertsOutput = {
  name: string
  cpuAlertId: string
  memoryAlertId: string
  storageAlertId: string
  iopsAlertId: string
  activeConnectionsAlertId: string
}

@export()
@description('Alert rule IDs deployed for a Storage Account.')
type storageAccountAlertsOutput = {
  name: string
  availabilityAlertId: string
  latencyAlertId: string
  transactionErrorsAlertId: string
}

@export()
@description('Alert rule IDs deployed for a Key Vault.')
type keyVaultAlertsOutput = {
  name: string
  availabilityAlertId: string
  saturationAlertId: string
  latencyAlertId: string
}

@export()
@description('Alert rule IDs deployed for a Cosmos DB account.')
type cosmosDbAlertsOutput = {
  name: string
  normalizedRuAlertId: string
  throttled429AlertId: string
  serverLatencyAlertId: string
}

@export()
@description('Alert rule IDs deployed for an AKS managed cluster.')
type aksAlertsOutput = {
  name: string
  nodeCpuAlertId: string
  nodeMemoryAlertId: string
  nodeDiskAlertId: string
  unhealthyPodsAlertId: string
}

@export()
@description('Activity Log health alert rule IDs.')
type healthAlertsOutput = {
  serviceHealthAlertId: string
  resourceHealthAlertId: string
}

@export()
@description('Alert rule IDs deployed for an Application Gateway.')
type appGatewayAlertsOutput = {
  name: string
  unhealthyHostsAlertId: string
  http5xxAlertId: string
  failedRequestsAlertId: string
}

@export()
@description('Alert rule IDs deployed for an Azure Cache for Redis instance.')
type redisCacheAlertsOutput = {
  name: string
  usedMemoryAlertId: string
  serverLoadAlertId: string
  connectedClientsAlertId: string
}

@export()
@description('Alert rule IDs deployed for a Virtual Machine.')
type virtualMachineAlertsOutput = {
  name: string
  cpuAlertId: string
  availableMemoryAlertId: string
  osDiskQueueAlertId: string
}

@export()
@description('Alert Processing Rule resource identity deployed for a maintenance window.')
type maintenanceWindowOutput = {
  name: string
  id: string
}
