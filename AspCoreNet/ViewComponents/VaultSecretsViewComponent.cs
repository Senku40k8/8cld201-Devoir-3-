using AspCoreNet.Services;
using Microsoft.AspNetCore.Mvc;

namespace AspCoreNet.ViewComponents;

public class VaultSecretsViewComponent : ViewComponent
{
    private readonly KeyVaultSecretsReader _reader;

    public VaultSecretsViewComponent(KeyVaultSecretsReader reader)
    {
        _reader = reader;
    }

    public async Task<IViewComponentResult> InvokeAsync()
    {
        var secrets = await _reader.ReadAsync(HttpContext.RequestAborted);
        return View(secrets);
    }
}
