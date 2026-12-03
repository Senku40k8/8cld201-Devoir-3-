using Azure.Core;
using Azure.Identity;

namespace AspCoreNet.Services;

internal static class AzureCredentialFactory
{
    public static TokenCredential Create()
    {
        // App Service exposes IDENTITY_ENDPOINT for its system-assigned managed identity.
        if (!string.IsNullOrEmpty(Environment.GetEnvironmentVariable("IDENTITY_ENDPOINT")))
        {
            return new ManagedIdentityCredential(ManagedIdentityId.SystemAssigned);
        }

        return new DefaultAzureCredential(new DefaultAzureCredentialOptions
        {
            ExcludeInteractiveBrowserCredential = true
        });
    }
}
