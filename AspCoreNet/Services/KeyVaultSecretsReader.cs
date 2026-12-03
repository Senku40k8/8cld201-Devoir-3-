using Azure;
using Azure.Security.KeyVault.Secrets;

namespace AspCoreNet.Services;

public sealed record VaultSecretsViewModel(
    bool Configured,
    string? Error,
    string PipelineSecretName,
    string? PipelineSecretValue,
    string RuntimeSecretName,
    string? RuntimeSecretValue,
    DateTimeOffset FetchedAtUtc,
    string? VaultUri);

/// <summary>
/// Reads Key Vault on every call. SecretClient does not cache secret values,
/// and these values are not stored in App Service settings.
/// </summary>
public sealed class KeyVaultSecretsReader
{
    private readonly SecretClient? _client;
    private readonly IConfiguration _config;
    private readonly ILogger<KeyVaultSecretsReader> _logger;

    public KeyVaultSecretsReader(IConfiguration config, ILogger<KeyVaultSecretsReader> logger)
    {
        _config = config;
        _logger = logger;

        var vaultUri = config["KeyVault:Uri"];
        if (!string.IsNullOrWhiteSpace(vaultUri))
        {
            _client = new SecretClient(new Uri(vaultUri), AzureCredentialFactory.Create());
        }
    }

    public async Task<VaultSecretsViewModel> ReadAsync(CancellationToken cancellationToken)
    {
        var fetchedAt = DateTimeOffset.UtcNow;
        var pipelineName = _config["KeyVault:PipelineSecretName"] ?? "pipeline-secret";
        var runtimeName = _config["KeyVault:RuntimeSecretName"] ?? "runtime-secret";
        var vaultUri = _config["KeyVault:Uri"];

        if (_client is null)
        {
            return new VaultSecretsViewModel(
                false,
                "Key Vault is not configured.",
                pipelineName,
                null,
                runtimeName,
                null,
                fetchedAt,
                vaultUri);
        }

        try
        {
            _logger.LogInformation(
                "Reading secrets {PipelineSecret} and {RuntimeSecret} from Key Vault.",
                pipelineName,
                runtimeName);

            var pipelineTask = _client.GetSecretAsync(pipelineName, cancellationToken: cancellationToken);
            var runtimeTask = _client.GetSecretAsync(runtimeName, cancellationToken: cancellationToken);
            await Task.WhenAll(pipelineTask, runtimeTask);

            var pipeline = await pipelineTask;
            var runtime = await runtimeTask;

            return new VaultSecretsViewModel(
                true,
                null,
                pipelineName,
                pipeline.Value.Value,
                runtimeName,
                runtime.Value.Value,
                fetchedAt,
                vaultUri);
        }
        catch (RequestFailedException ex)
        {
            _logger.LogError(ex, "Key Vault rejected the secret read.");
            return new VaultSecretsViewModel(
                true,
                $"Key Vault returned {ex.Status}. {ex.Message}",
                pipelineName,
                null,
                runtimeName,
                null,
                fetchedAt,
                vaultUri);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to read secrets from Key Vault.");
            return new VaultSecretsViewModel(
                true,
                ex.Message,
                pipelineName,
                null,
                runtimeName,
                null,
                fetchedAt,
                vaultUri);
        }
    }
}
