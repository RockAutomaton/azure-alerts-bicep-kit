metadata name = 'Azure Monitor Action Group'
metadata description = 'Deploys an Azure Monitor Action Group with Common Alert Schema enabled by default across email, webhook (optional Entra ID auth), SMS, and ARM role receivers.'

targetScope = 'resourceGroup'

import {
  emailReceiverConfig
  webhookReceiverConfig
  smsReceiverConfig
  armRoleReceiverConfig
  tagsMap
} from '../types/alert-types.bicep'

@description('Resource name of the Azure Monitor Action Group.')
param name string

@description('Short name shown in SMS and email alerts (1-12 characters).')
@minLength(1)
@maxLength(12)
param groupShortName string

@description('Indicates whether this Action Group is enabled.')
param enabled bool = true

@description('Email receivers to notify.')
param emailReceivers emailReceiverConfig[] = []

@description('Webhook receivers to notify (Slack/Teams/PagerDuty/custom).')
param webhookReceivers webhookReceiverConfig[] = []

@description('SMS receivers to notify.')
param smsReceivers smsReceiverConfig[] = []

@description('Azure RBAC role receivers to notify.')
param armRoleReceivers armRoleReceiverConfig[] = []

@description('Tags applied to the Action Group.')
param tags tagsMap = {}

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: name
  location: 'global'
  tags: tags
  properties: {
    groupShortName: groupShortName
    enabled: enabled
    emailReceivers: [
      for receiver in emailReceivers: {
        name: receiver.name
        emailAddress: receiver.emailAddress
        useCommonAlertSchema: receiver.?useCommonAlertSchema ?? true
      }
    ]
    webhookReceivers: [
      for receiver in webhookReceivers: (receiver.?useAadAuth ?? false)
        ? {
            name: receiver.name
            serviceUri: receiver.serviceUri
            useCommonAlertSchema: receiver.?useCommonAlertSchema ?? true
            useAadAuth: true
            objectId: receiver.?objectId
            identifierUri: receiver.?identifierUri
            tenantId: receiver.?tenantId
          }
        : {
            name: receiver.name
            serviceUri: receiver.serviceUri
            useCommonAlertSchema: receiver.?useCommonAlertSchema ?? true
          }
    ]
    smsReceivers: [
      for receiver in smsReceivers: {
        name: receiver.name
        countryCode: receiver.countryCode
        phoneNumber: receiver.phoneNumber
      }
    ]
    armRoleReceivers: [
      for receiver in armRoleReceivers: {
        name: receiver.name
        // roleId expects a built-in/custom role definition GUID, not a full ARM resource ID.
        #disable-next-line use-resource-id-functions
        roleId: receiver.roleId
        useCommonAlertSchema: receiver.?useCommonAlertSchema ?? true
      }
    ]
  }
}

@description('Resource ID of the deployed Action Group.')
output id string = actionGroup.id

@description('Name of the deployed Action Group.')
output name string = actionGroup.name
