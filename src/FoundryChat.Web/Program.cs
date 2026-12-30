using Azure.AI.Projects;
using Azure.Identity;
using FoundryChat.Web.Services;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddRazorPages();
builder.Services.AddDistributedMemoryCache();
builder.Services.AddSession(options =>
{
    options.IdleTimeout = TimeSpan.FromMinutes(30);
    options.Cookie.HttpOnly = true;
    options.Cookie.IsEssential = true;
    options.Cookie.SameSite = SameSiteMode.Lax;
});

var endpoint = builder.Configuration["FOUNDRY_PROJECT_ENDPOINT"];
if (!Uri.TryCreate(endpoint, UriKind.Absolute, out var endpointUri) || endpointUri.Scheme != Uri.UriSchemeHttps)
    throw new InvalidOperationException("FOUNDRY_PROJECT_ENDPOINT must be an HTTPS endpoint.");
var deployment = builder.Configuration["FOUNDRY_MODEL_DEPLOYMENT"]
    ?? throw new InvalidOperationException("FOUNDRY_MODEL_DEPLOYMENT is not configured.");
builder.Services.AddSingleton(new AIProjectClient(endpointUri, new DefaultAzureCredential()));
builder.Services.AddSingleton(sp => new ChatService(sp.GetRequiredService<AIProjectClient>(), deployment));

var app = builder.Build();
if (!app.Environment.IsDevelopment())
    app.UseExceptionHandler("/Error");

// APIM strips /chat before forwarding, but generated links must retain it.
app.Use(async (context, next) =>
{
    if (context.Request.Headers["X-Forwarded-Prefix"] == "/chat")
        context.Request.PathBase = "/chat";
    await next();
});
app.UseStaticFiles();
app.UseRouting();
app.UseSession();
app.MapRazorPages();
app.Run();
