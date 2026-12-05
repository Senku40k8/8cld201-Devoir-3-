// =====================================================================
// 8CLD201 — Devoir 3 — Infrastructure complète (déployée par le pipeline)
// Portée : le groupe de ressources (créé par le pipeline avant ce déploiement)
// =====================================================================

targetScope = 'resourceGroup'

// ---------- Paramètres ----------

@description('Région des ressources. Le pipeline crée le groupe dans canadacentral.')
param location string = resourceGroup().location

@description('Suffixe unique des noms (code permanent en minuscules).')
@minLength(3)
@maxLength(20)
param suffixe string = 'rouf30040400'

@description('Référence SKU du plan App Service. S1 = plus petit niveau avec slots.')
param appServiceSku string = 'S1'

@description('Nom du slot de préproduction.')
param stagingSlotName string = 'staging'

@description('Étiquette de l\'image construite par ce build ($(Build.BuildId)).')
param imageTag string

@description('linuxFxVersion actuellement en production, relu par le pipeline. Vide au premier déploiement.')
param productionLinuxFxVersion string = ''

@description('Identifiant d\'objet du principal de la connexion de service.')
param pipelinePrincipalId string

@description('Courriel qui reçoit l\'alerte de latence.')
param alertEmail string

@description('Seuil de l\'alerte, en millisecondes (temps de réponse moyen).')
param seuilMs int = 500

param pipelineSecretName string = 'pipeline-secret'
param runtimeSecretName string = 'runtime-secret'
param imagesContainerName string = 'images'

// ---------- Noms ----------

var nomCoffre = 'kv-${suffixe}'                // 3-24 caractères, unique dans Azure
var nomStockage = 'st${suffixe}'               // minuscules et chiffres, unique dans Azure
var nomRegistre = 'acr${suffixe}'              // alphanumérique, unique dans Azure
var nomPlan = 'plan-devoir3-${suffixe}'
var nomSite = 'app-devoir3-${suffixe}'
var nomLogs = 'log-devoir3-${suffixe}'
var nomInsights = 'appi-devoir3-${suffixe}'
var nomImage = 'devoir3'

// ---------- Identifiants des rôles intégrés (fixes dans tout Azure) ----------

var roleKeyVaultSecretsUser = '4633458b-17de-408a-b874-0445c86b69e6'
var roleKeyVaultSecretsOfficer = 'b86a8fe4-44ce-4948-aee5-eccb2c155cd7'
var roleStorageBlobDataReader = '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'
var roleStorageBlobDataContributor = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
var roleAcrPull = '7f951dda-4ed3-4680-a7ca-43fe172d538d'

// =====================================================================
// Supervision : Log Analytics + Application Insights
// =====================================================================

resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: nomLogs
  location: location
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

resource insights 'Microsoft.Insights/components@2020-02-02' = {
  name: nomInsights
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logs.id
  }
}

// =====================================================================
// Key Vault (modèle RBAC, pas de stratégies d'accès)
// =====================================================================

resource coffre 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: nomCoffre
  location: location
  properties: {
    tenantId: subscription().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: true
    // enablePurgeProtection volontairement absent (exigence du devoir)
  }
}

// =====================================================================
// Stockage : blobs privés, sans clé partagée
// =====================================================================

resource stockage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: nomStockage
  location: location
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: stockage
  name: 'default'
}

resource conteneurImages 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: imagesContainerName
  properties: {
    publicAccess: 'None'
  }
}

// =====================================================================
// Azure Container Registry (sans utilisateur administrateur)
// =====================================================================

resource registre 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: nomRegistre
  location: location
  sku: { name: 'Basic' }
  properties: {
    adminUserEnabled: false
  }
}

// =====================================================================
// Plan App Service Linux S1 + application web + slot staging
// =====================================================================

resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: nomPlan
  location: location
  kind: 'linux'
  sku: {
    name: appServiceSku
    tier: 'Standard'
  }
  properties: {
    reserved: true // obligatoire pour un plan Linux
  }
}

// Production : garde l'image relue par le pipeline, sinon l'étiquette "attente" (inexistante).
var imageProduction = empty(productionLinuxFxVersion)
  ? 'DOCKER|${registre.properties.loginServer}/${nomImage}:attente'
  : productionLinuxFxVersion

// Staging : reçoit toujours la nouvelle image de ce build.
var imageStaging = 'DOCKER|${registre.properties.loginServer}/${nomImage}:${imageTag}'

// Paramètres d'application communs (aucune valeur de secret ici).
var parametresApplication = [
  { name: 'KeyVault__Uri', value: coffre.properties.vaultUri }
  { name: 'KeyVault__PipelineSecretName', value: pipelineSecretName }
  { name: 'KeyVault__RuntimeSecretName', value: runtimeSecretName }
  { name: 'Storage__AccountName', value: stockage.name }
  { name: 'Storage__ContainerName', value: imagesContainerName }
  { name: 'WEBSITES_PORT', value: '8080' }
  { name: 'WEBSITES_ENABLE_APP_SERVICE_STORAGE', value: 'false' }
  { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: insights.properties.ConnectionString }
]

resource site 'Microsoft.Web/sites@2023-12-01' = {
  name: nomSite
  location: location
  kind: 'app,linux,container'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: imageProduction
      acrUseManagedIdentityCreds: true
      alwaysOn: false // pas de ping de fond : sinon il fait osciller l alerte de latence
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      appSettings: parametresApplication
    }
  }
}

resource slotStaging 'Microsoft.Web/sites/slots@2023-12-01' = {
  parent: site
  name: stagingSlotName
  location: location
  kind: 'app,linux,container'
  identity: { type: 'SystemAssigned' } // identité distincte de la production
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: imageStaging
      acrUseManagedIdentityCreds: true
      alwaysOn: false // pas de ping de fond : sinon il fait osciller l alerte de latence
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      appSettings: parametresApplication
    }
  }
}

// =====================================================================
// Attributions de rôles (plus petit privilège)
// =====================================================================

// Les deux identités du site (production et staging) reçoivent les trois mêmes rôles,
// car l'identité managée ne suit pas l'échange de slots.
// Les noms des attributions doivent être connus avant le déploiement :
// on boucle sur des clés fixes, et l'identifiant de l'identité est lu ensuite.
var identitesSite = [ 'production', 'staging' ]

resource siteLitSecrets 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for cle in identitesSite: {
    name: guid(coffre.id, nomSite, cle, roleKeyVaultSecretsUser)
    scope: coffre
    properties: {
      roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleKeyVaultSecretsUser)
      principalId: cle == 'production' ? site.identity.principalId : slotStaging.identity.principalId
      principalType: 'ServicePrincipal'
    }
  }
]

resource siteLitBlobs 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for cle in identitesSite: {
    name: guid(stockage.id, nomSite, cle, roleStorageBlobDataReader)
    scope: stockage
    properties: {
      roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleStorageBlobDataReader)
      principalId: cle == 'production' ? site.identity.principalId : slotStaging.identity.principalId
      principalType: 'ServicePrincipal'
    }
  }
]

resource siteTireRegistre 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for cle in identitesSite: {
    name: guid(registre.id, nomSite, cle, roleAcrPull)
    scope: registre
    properties: {
      roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleAcrPull)
      principalId: cle == 'production' ? site.identity.principalId : slotStaging.identity.principalId
      principalType: 'ServicePrincipal'
    }
  }
]

// Principal du pipeline : écrit les secrets et téléverse les images.
resource pipelineEcritSecrets 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(coffre.id, pipelinePrincipalId, roleKeyVaultSecretsOfficer)
  scope: coffre
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleKeyVaultSecretsOfficer)
    principalId: pipelinePrincipalId
    principalType: 'ServicePrincipal'
  }
}

resource pipelineEcritBlobs 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(stockage.id, pipelinePrincipalId, roleStorageBlobDataContributor)
  scope: stockage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleStorageBlobDataContributor)
    principalId: pipelinePrincipalId
    principalType: 'ServicePrincipal'
  }
}

// =====================================================================
// Alerte : temps de réponse moyen > seuil, sur 5 minutes, évaluée chaque minute
// =====================================================================

resource groupeActions 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: 'ag-devoir3-${suffixe}'
  location: 'global'
  properties: {
    groupShortName: 'devoir3'
    enabled: true
    emailReceivers: [
      {
        name: 'courriel-alerte'
        emailAddress: alertEmail
        useCommonAlertSchema: true
      }
    ]
  }
}

resource alerteLatence 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alerte-latence-devoir3'
  location: 'global'
  properties: {
    description: 'Temps de réponse moyen supérieur à ${seuilMs} ms'
    severity: 2
    enabled: true
    scopes: [ insights.id ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'DureeMoyenne'
          metricNamespace: 'microsoft.insights/components'
          metricName: 'requests/duration'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: seuilMs
        }
      ]
    }
    actions: [
      { actionGroupId: groupeActions.id }
    ]
  }
}

// ---------- Sorties (utilisées par le pipeline) ----------

output webAppName string = site.name
output stagingSlotName string = slotStaging.name
output acrName string = registre.name
output keyVaultName string = coffre.name
output storageAccountName string = stockage.name
output productionUrl string = 'https://${site.properties.defaultHostName}'
output stagingUrl string = 'https://${slotStaging.properties.defaultHostName}'
