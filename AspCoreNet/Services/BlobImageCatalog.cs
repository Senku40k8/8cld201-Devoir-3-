using Azure.Storage.Blobs;

namespace AspCoreNet.Services;

public sealed record GalleryImage(string Name, string Url);

public sealed class ImageContent
{
    public required Stream Content { get; init; }
    public required string ContentType { get; init; }
}

public sealed class BlobImageCatalog
{
    private static readonly HashSet<string> ImageExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp"
    };

    private readonly BlobContainerClient? _container;

    public BlobImageCatalog(IConfiguration config)
    {
        var accountName = config["Storage:AccountName"];
        ContainerName = string.IsNullOrWhiteSpace(config["Storage:ContainerName"])
            ? "images"
            : config["Storage:ContainerName"]!;
        AccountName = accountName;

        if (!string.IsNullOrWhiteSpace(accountName))
        {
            var service = new BlobServiceClient(
                new Uri($"https://{accountName}.blob.core.windows.net"),
                AzureCredentialFactory.Create());
            _container = service.GetBlobContainerClient(ContainerName);
        }
    }

    public string? AccountName { get; }
    public string ContainerName { get; }
    public bool IsConfigured => _container is not null;

    public async Task<IReadOnlyList<GalleryImage>> ListAsync(CancellationToken cancellationToken)
    {
        if (_container is null)
        {
            return [];
        }

        var images = new List<GalleryImage>();
        await foreach (var blob in _container.GetBlobsAsync(cancellationToken: cancellationToken))
        {
            if (!IsImageFile(blob.Name) || !IsSafeBlobName(blob.Name))
            {
                continue;
            }

            images.Add(new GalleryImage(blob.Name, "/media/" + Uri.EscapeDataString(blob.Name)));
        }

        images.Sort((left, right) => string.Compare(left.Name, right.Name, StringComparison.OrdinalIgnoreCase));
        return images;
    }

    public async Task<ImageContent?> OpenAsync(string name, CancellationToken cancellationToken)
    {
        if (_container is null || !IsSafeBlobName(name))
        {
            return null;
        }

        var blob = _container.GetBlobClient(name);
        if (!await blob.ExistsAsync(cancellationToken))
        {
            return null;
        }

        var download = await blob.DownloadStreamingAsync(cancellationToken: cancellationToken);
        var contentType = download.Value.Details.ContentType;
        if (string.IsNullOrWhiteSpace(contentType) || contentType == "application/octet-stream")
        {
            contentType = ContentTypeFor(name);
        }

        return new ImageContent
        {
            Content = download.Value.Content,
            ContentType = contentType
        };
    }

    private static bool IsSafeBlobName(string name)
    {
        if (string.IsNullOrWhiteSpace(name) || name.Length > 200)
        {
            return false;
        }

        if (name.Contains('/') || name.Contains('\\') || name.Contains("..", StringComparison.Ordinal))
        {
            return false;
        }

        return IsImageFile(name);
    }

    private static bool IsImageFile(string name)
    {
        return ImageExtensions.Contains(Path.GetExtension(name));
    }

    private static string ContentTypeFor(string name)
    {
        return Path.GetExtension(name).ToLowerInvariant() switch
        {
            ".jpg" or ".jpeg" => "image/jpeg",
            ".png" => "image/png",
            ".gif" => "image/gif",
            ".webp" => "image/webp",
            ".bmp" => "image/bmp",
            _ => "application/octet-stream"
        };
    }
}
