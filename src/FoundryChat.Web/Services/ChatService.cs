using Azure.AI.Extensions.OpenAI;
using Azure.AI.Projects;
using Azure.AI.Projects.Agents;
using FoundryChat.Web.Models;
using OpenAI.Responses;

// The Responses types are still marked as evaluation APIs by the SDK.
#pragma warning disable OPENAI001, AAIP002

namespace FoundryChat.Web.Services;

public class ChatService(AIProjectClient projectClient, string deployment)
{
    private const string AgentName = "foundry-chat-agent";
    private readonly SemaphoreSlim _agentLock = new(1, 1);
    private ProjectResponsesClient? _responses;

    public async Task<string> SendMessageAsync(IReadOnlyList<ChatMessage> history)
    {
        var responses = await GetAgentClientAsync();
        var options = new CreateResponseOptions();
        foreach (var message in history.TakeLast(20))
        {
            options.InputItems.Add(message.Role == "assistant"
                ? ResponseItem.CreateAssistantMessageItem(message.Content)
                : ResponseItem.CreateUserMessageItem(message.Content));
        }
        ResponseResult response = await responses.CreateResponseAsync(options);
        var reply = response.GetOutputText();
        return string.IsNullOrWhiteSpace(reply)
            ? throw new InvalidOperationException($"The agent returned no text (status {response.Status}).")
            : reply;
    }

    // Created on first use so a private endpoint or RBAC delay does not crash the pod at startup.
    private async Task<ProjectResponsesClient> GetAgentClientAsync()
    {
        if (_responses is not null) return _responses;
        await _agentLock.WaitAsync();
        try
        {
            if (_responses is null)
            {
                var definition = new DeclarativeAgentDefinition(deployment)
                {
                    Instructions = "You are a helpful AI assistant. Answer concisely and clearly."
                };
                ProjectsAgentVersion agent = await projectClient.AgentAdministrationClient
                    .CreateAgentVersionAsync(AgentName, new ProjectsAgentVersionCreationOptions(definition));
                _responses = projectClient.ProjectOpenAIClient
                    .GetProjectResponsesClientForAgent(new AgentReference(agent.Name, agent.Version));
            }
            return _responses;
        }
        finally
        {
            _agentLock.Release();
        }
    }
}
