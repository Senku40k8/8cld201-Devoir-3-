# Devoir 3 - Livrables

Fabien Roux (ROUF30040400)

- Dépôt : https://dev.azure.com/fabienroux26/8cld201-devoir3/_git/8cld201-devoir3
- Dernière exécution réussie : https://dev.azure.com/fabienroux26/8cld201-devoir3/_build/results?buildId=41
- Staging : https://app-devoir3-rouf30040400-staging.azurewebsites.net
- Production : https://app-devoir3-rouf30040400.azurewebsites.net

Fichiers ajoutés : `Dockerfile`, `.dockerignore`, `infra/main.bicep`, `azure-pipelines.yml` et `kql/latence.kql` (requête qui retrouve les appels lents sur `/lent`).

Les ressources sont dans `rg-rouf30040400` (canadacentral). L'image `devoir3:<numéro de build>` est construite par `az acr build` dans `acrrouf30040400`. Les captures sont remises sur Moodle.
