using System.Text.Json;
using FoundryChat.Web.Models;
using FoundryChat.Web.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace FoundryChat.Web.Pages;

public class IndexModel(ChatService chatService, ILogger<IndexModel> logger) : PageModel
{
    private const string HistoryKey = "chat-history";
    [BindProperty]
    public string UserInput { get; set; } = string.Empty;
    public List<ChatMessage> Messages { get; set; } = [];
    public string ErrorMessage { get; set; } = string.Empty;

    public void OnGet() => HttpContext.Session.Remove(HistoryKey);

    public async Task<IActionResult> OnPostAsync()
    {
        Messages = JsonSerializer.Deserialize<List<ChatMessage>>(HttpContext.Session.GetString(HistoryKey) ?? "[]") ?? [];
        if (string.IsNullOrWhiteSpace(UserInput)) return Page();
        if (UserInput.Length > 4000)
        {
            ErrorMessage = "Please enter at most 4000 characters.";
            return Page();
        }

        Messages.Add(new ChatMessage { Role = "user", Content = UserInput });
        try
        {
            var reply = await chatService.SendMessageAsync(Messages);
            Messages.Add(new ChatMessage { Role = "assistant", Content = reply });
            Messages = Messages.TakeLast(20).ToList();
            HttpContext.Session.SetString(HistoryKey, JsonSerializer.Serialize(Messages));
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Error contacting Azure OpenAI");
            Messages.RemoveAt(Messages.Count - 1);
            ErrorMessage = "The AI service could not complete your request. Please try again.";
        }
        UserInput = string.Empty;
        return Page();
    }
}
