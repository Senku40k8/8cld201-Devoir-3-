using AspCoreNet.Services;
using Azure.Monitor.OpenTelemetry.AspNetCore;
using Microsoft.AspNetCore.HttpOverrides;

var builder = WebApplication.CreateBuilder(args);

builder.Services.Configure<ForwardedHeadersOptions>(options =>
{
    options.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
    options.KnownIPNetworks.Clear();
    options.KnownProxies.Clear();
});

var chaineInsights = builder.Configuration["APPLICATIONINSIGHTS_CONNECTION_STRING"];
if (!string.IsNullOrWhiteSpace(chaineInsights))
{
    builder.Services.AddOpenTelemetry().UseAzureMonitor();
}

builder.Services.AddRazorPages();
builder.Services.AddSingleton<KeyVaultSecretsReader>();
builder.Services.AddSingleton<BlobImageCatalog>();

var app = builder.Build();

app.UseForwardedHeaders();

if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Error");
    app.UseHsts();
}

app.Use(async (context, next) =>
{
    context.Response.OnStarting(() =>
    {
        var contentType = context.Response.ContentType;
        if (contentType is not null && contentType.Contains("text/html", StringComparison.OrdinalIgnoreCase))
        {
            context.Response.Headers.CacheControl = "no-store, no-cache, must-revalidate";
            context.Response.Headers.Pragma = "no-cache";
            context.Response.Headers.Expires = "0";
        }

        return Task.CompletedTask;
    });

    await next();
});

app.UseHttpsRedirection();
app.UseRouting();
app.UseAuthorization();
app.MapStaticAssets();
app.MapRazorPages()
   .WithStaticAssets();

app.MapGet("/media/{name}", async (string name, BlobImageCatalog catalog, CancellationToken cancellationToken) =>
{
    var file = await catalog.OpenAsync(name, cancellationToken);
    return file is null
        ? Results.NotFound()
        : Results.Stream(file.Content, file.ContentType);
});

app.MapGet("/health", () => Results.Ok(new { etat = "sain" }));

app.MapGet("/lent", async (CancellationToken cancellationToken) =>
{
    await Task.Delay(TimeSpan.FromMilliseconds(800), cancellationToken);
    return Results.Ok(new { dureeMs = 800, cause = "SELECT * FROM commandes" });
});

app.Run();
