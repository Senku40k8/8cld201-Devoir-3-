using AspCoreNet.Services;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace AspCoreNet.Pages;

public class IndexModel : PageModel
{
    private readonly BlobImageCatalog _images;
    private readonly ILogger<IndexModel> _logger;

    public IndexModel(BlobImageCatalog images, ILogger<IndexModel> logger)
    {
        _images = images;
        _logger = logger;
    }

    public IReadOnlyList<GalleryImage> Images { get; private set; } = [];
    public string? ImageError { get; private set; }
    public bool StorageConfigured => _images.IsConfigured;
    public string? StorageAccountName => _images.AccountName;
    public string ContainerName => _images.ContainerName;

    public async Task OnGetAsync(CancellationToken cancellationToken)
    {
        if (!_images.IsConfigured)
        {
            return;
        }

        try
        {
            Images = await _images.ListAsync(cancellationToken);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to list images from storage.");
            ImageError = ex.Message;
        }
    }
}
