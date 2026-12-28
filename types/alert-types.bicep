// Shared user-defined types for azure-alerts-bicep-kit.

@export()
@description('Email receiver configuration for an Azure Monitor Action Group.')
type emailReceiverConfig = {
  @description('Unique receiver display name within the Action Group.')
  name: string
  @description('Destination email address.')
  emailAddress: string
  @description('Use the Azure Monitor Common Alert Schema. Defaults to true.')
  useCommonAlertSchema: bool?
}

@export()
@description('Webhook receiver configuration for an Azure Monitor Action Group.')
type webhookReceiverConfig = {
  @description('Unique receiver display name within the Action Group.')
  name: string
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
  @description('Unique receiver display name within the Action Group.')
  name: string
  @description('Country calling code without leading "+" (for example, "1").')
  countryCode: string
  @description('Destination phone number digits only.')
  phoneNumber: string
}

@export()
@description('Azure RBAC role receiver configuration for an Azure Monitor Action Group.')
type armRoleReceiverConfig = {
  @description('Unique receiver display name within the Action Group.')
  name: string
  @description('Built-in or custom ARM role definition ID (GUID).')
  roleId: string
  @description('Use the Azure Monitor Common Alert Schema. Defaults to true.')
  useCommonAlertSchema: bool?
}

@export()
@description('Target Azure Container App and optional alert threshold overrides.')
type containerAppTargetConfig = {
  @description('Full Azure resource ID of the Container App.')
  resourceId: string
  @description('Optional short name used in alert rule names. Defaults to the resource name parsed from resourceId.')
  name: string?
  @description('Average CPU percentage threshold over 5 minutes (Sev 2). Defaults to 85.')
  cpuThresholdPercent: int?
  @description('Average memory percentage threshold over 5 minutes (Sev 2). Defaults to 85.')
  memoryThresholdPercent: int?
  @description('Total container restart count threshold over 15 minutes (Sev 1). Defaults to 3.')
  restartCountThreshold: int?
  @description('Total HTTP 5xx request count threshold over 5 minutes (Sev 1). Defaults to 10; set to 0 to disable for non-HTTP workers.')
  http5xxThreshold: int?
  @description('Minimum average running replicas over 5 minutes (Sev 1). Defaults to 0 (disabled for scale-to-zero apps); set >= 1 to enable.')
  minReplicasThreshold: int?
}

@export()
@description('Target Azure Service Bus namespace and optional alert threshold overrides.')
type serviceBusConfig = {
  @description('Full Azure resource ID of the Service Bus namespace.')
  namespaceId: string
  @description('Optional short name used in alert rule names. Defaults to the resource name parsed from namespaceId.')
  name: string?
  @description('Warning threshold for maximum dead-lettered messages per entity over 5 minutes (Sev 2). Defaults to 1.')
  dlqWarningThreshold: int?
  @description('Critical threshold for maximum dead-lettered messages per entity over 5 minutes (Sev 1). Defaults to 50.')
  dlqCriticalThreshold: int?
  @description('Queue or topic EntityName filter values for dimension splitting. Defaults to ["*"] (all entities).')
  entityNames: string[]?
  @description('Total Service Bus server errors over 5 minutes (Sev 1). Defaults to 5; set to 0 to disable.')
  serverErrorsThreshold: int?
  @description('Total Service Bus throttled requests over 15 minutes (Sev 2). Defaults to 20; set to 0 to disable.')
  throttledRequestsThreshold: int?
}

@export()
@description('Target Log Analytics workspace and optional ingestion alert threshold overrides.')
type logAnalyticsIngestionConfig = {
  @description('Full Azure resource ID of the Log Analytics workspace.')
  workspaceId: string
  @description('Azure region of the Log Analytics workspace. scheduledQueryRules must match this region; defaults to resourceGroup().location.')
  workspaceLocation: string?
  @description('Optional short name used in alert rule names. Defaults to the resource name parsed from workspaceId.')
  name: string?
  @description('Multiplier over the preceding 47-hour rolling hourly average per billable DataType. Defaults to 3.')
  spikeMultiplier: int?
  @description('Minimum billable ingestion (MB/hr) required before the spike alert can fire, suppressing low-volume noise. Defaults to 1024.')
  minSpikeHourlyMb: int?
  @description('Hard 24-hour billable ingestion cap in GB (Sev 1 FinOps guardrail). Defaults to 25; set to 0 to disable.')
  dailyCapGb: int?
  @description('Skip KQL schema validation at deployment time so rules deploy cleanly on fresh workspaces. Defaults to true.')
  skipQueryValidation: bool?
}
