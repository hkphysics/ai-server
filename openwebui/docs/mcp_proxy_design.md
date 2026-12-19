# MCP Proxy Design: Multiplexing and Multi-User Access for OpenWebUI Agent Architecture

## 1. The Two Problems

### Problem 1: Multiplexing MCP Through a Proxy

In this project, we have multiple Jupyter AI agents that need to share MCP (Model Context Protocol) connections across multiple users. The key agents include:

- **jupyternaut** - The default AI persona in Jupyter AI, handling chat and notebook interactions
- **jupyter-ai-personas** - Custom AI personas that can be @-mentioned for multi-agent collaboration
- **jupyter-ai-router** - The message routing layer that manages chat sessions and routes messages to appropriate callbacks
- **PiBot** - The Docker-first bridge that connects OpenWebUI to the Jupyter AI ecosystem

Each user needs access to these agents while maintaining separate MCP connections, but the design needs to account for the specific architectures of these agents.

### Problem 2: Handling Multi-User Access

The Jupyter AI ecosystem uses a single-user server model where each user gets their own Jupyter server instance. The MCP extension runs inside each single-user server, but needs to multiplex connections through a proxy to efficiently manage resources across multiple users.

## 2. Suggested Design

### Architecture Diagram

[TBD - should be updated to reflect the specific agents in this project]

### Core Design Decision: Agents, Not OpenWebUI, Own the MCP Connection

The key insight is that **agents, not OpenWebUI, should own the MCP connections**. In this project:

- **jupyternaut** owns the MCP connection for the default AI persona
- **jupyter-ai-personas** own MCP connections for custom personas
- **jupyter-ai-router** manages message routing between agents and users via its observer-based architecture
- **PiBot** acts as the bridge between OpenWebUI and the Jupyter AI agents via webhook relay

Each agent maintains its own MCP connection to the Jupyter Hub, and the proxy multiplexes these connections based on user identity.

## 3. Recommended Stack (Open Source Only)

### Agent Gateway Config (`agentgateway-config.yaml`)

This config defines how agents connect to JupyterHub and how MCP tools are exposed:

```yaml
agentgateway-config.yaml:
  # Agent-specific MCP tool configurations
  agent-specific:
    jupyternaut:
      tools:
        - jupyter_ai_tools.toolkits.file_system:read
        - jupyter_ai_tools.toolkits.file_system:write
        - jupyter_ai_tools.toolkits.notebook:edit_cell
        - jupyter_ai_tools.toolkits.notebook:add_cell
        - jupyter_ai_tools.toolkits.git:git_status
        - jupyterlab_commands_toolkit.tools:open_document
```

### JupyterHub Config (`jupyterhub_config.py`)

The existing MCP extension configuration already supports multiple agents via `c.MCPExtensionApp.mcp_tools`.

```python
c.MCPExtensionApp.mcp_tools = [
    # File system operations (jupyter-ai-tools)
    "jupyter_ai_tools.toolkits.file_system:read",
    "jupyter_ai_tools.toolkits.file_system:write", 
    "jupyter_ai_tools.toolkits.file_system:edit",
    "jupyter_ai_tools.toolkits.file_system:ls",
    "jupyter_ai_tools.toolkits.file_system:glob",
    
    # Notebook operations (jupyter-ai-tools)
    "jupyter_ai_tools.toolkits.notebook:read_notebook",
    "jupyter_ai_tools.toolkits.notebook:edit_cell",
    "jupyter_ai_tools.toolkits.notebook:add_cell", 
    "jupyter_ai_tools.toolkits.notebook:delete_cell",
    "jupyter_ai_tools.toolkits.notebook:create_notebook",
    
    # Git operations (jupyter-ai-tools)
    "jupyter_ai_tools.toolkits.git:git_status",
    "jupyter_ai_tools.toolkits.git:git_add",
    "jupyter_ai_tools.toolkits.git:git_commit",
    "jupyter_ai_tools.toolkits.git:git_push",
    
    # JupyterLab operations (jupyterlab-commands-toolkit)
    "jupyterlab_commands_toolkit.tools:clear_all_outputs_in_notebook",
    "jupyterlab_commands_toolkit.tools:open_document",
    "jupyterlab_commands_toolkit.tools:open_markdown_file_in_preview_mode",
    "jupyterlab_commands_toolkit.tools:show_diff_of_current_notebook",
    
    # Utility functions  
    "os:getcwd",
    "json:dumps",
    "time:time",
    "platform:system",
]
```

### Docker Compose Configuration

The `compose.yml` file shows how different services are configured with profiles to enable/disable the traefik proxy.

## 4. Interaction with the Jupyter AI Ecosystem (`/mnt/shared/ai/`)

The MCP proxy must integrate with the existing Jupyter AI subsystems under `/mnt/shared/ai/`. Each subsystem has a distinct role:

### jupyternaut (`jupyter-ai-jupyternaut`)

The default AI persona provided by Jupyter AI. It handles chat and notebook interactions and maintains conversation memory. In the MCP proxy design:

- jupyternaut owns its MCP connection to JupyterHub
- It uses the standard `jupyter_ai_tools` MCP tools (file system, notebook, git operations)
- Conversation memory can persist across sessions via the `persistence` extra

### Router (`jupyter-ai-router`)

The core message routing layer. It:

- Automatically detects new chat sessions via `ChatManager` lifecycle events
- Routes messages to registered callbacks based on message type (slash commands vs regular messages)
- Is available to other extensions via `settings["jupyter-ai"]["router"]`
- Manages chat lifecycle via `connect_chat`/`disconnect_chat` and observer callbacks

### Personas (`jupyter-ai-personas` and `jupyter-ai-persona-manager`)

Custom AI personas that can be @-mentioned for multi-agent collaboration:

- Each persona has its own `process_message` method and MCP server settings
- Personas use `@`-mentions to dispatch tasks between agents
- Multi-agent collaboration (MAC) allows personas to delegate work to each other

### LiteLLM (`jupyter-ai-litellm`)

Minimal LLM integration with focused scope for model selection and routing.

### PiBot (`openpibot/`)

Docker-first Pi bridge for OpenWebUI that connects OpenWebUI to the Jupyter AI ecosystem:

- Acts as a webhook relay between OpenWebUI and Jupyter AI agents
- Handles file downloads and container management
- Provides the bridge for MCP tool calls originating from OpenWebUI

### MCP Server Models (`jupyter-ai-persona-manager`)

The persona manager already defines MCP server configuration models following Agent Client Protocol schemas, including identity headers for tracing tool calls back to personas:

```python
CHAT_ID_HEADER = "X-Jupyter-Chat-Id"
PERSONA_ID_HEADER = "X-JupyterAI-Persona-Id"
```

## 5. Docker Compose

### Agent Gateway Config (`agentgateway-config.yaml`)

```yaml
agentgateway-config.yaml:
  agent-specific:
    jupyternaut:
      tools:
        - jupyter_ai_tools.toolkits.file_system:read
        - jupyter_ai_tools.toolkits.file_system:write
        - jupyter_ai_tools.toolkits.notebook:edit_cell
        - jupyter_ai_tools.toolkits.notebook:add_cell
        - jupyter_ai_tools.toolkits.git:git_status
        - jupyterlab_commands_toolkit.tools:open_document
```

### Jupyter Single-User Dockerfile (`jupyter-mcp-image/Dockerfile`)

```dockerfile
FROM jupyter/base-notebook:latest

# Install MCP server extension
RUN pip install jupyter-server-mcp

# Configure MCP extension to mount at /mcp
ENV JUPYTER_MCP_SERVER_MOUNT=/mcp

CMD ["jupyter", "server", "extension", "enable", "jupyter_mcp", "mcp_server"]
```

### Jupyter Config Enables the MCP Server Extension on Startup

```python
c.MCPExtensionApp.mcp_tools = [
    # File system operations (jupyter-ai-tools)
    "jupyter_ai_tools.toolkits.file_system:read",
    # ... rest of the MCP tools
]
```

## 6. Config Changes Required (No Code Applied)

### A. OpenWebUI (if you want OpenWebUI to see MCP tools directly)

### B. Your Custom Agent

### C. JupyterHub

## 7. MCP Proxy Options (Open Source Only)

- Single-User Server Model: Each user gets their own Jupyter server instance with the MCP extension running inside it. This is already configured in the existing JupyterHub setup.
- Proxy Multiplexing: The proxy should multiplex MCP connections based on user identity, agent type, and session context.
- Connection Pooling: Implement connection pooling to efficiently manage MCP connections across multiple users and agents.

## 8. Summary of Rationale

The key rationale for this design is that:

1. **Agents should own their MCP connections** - This aligns with the Jupyter AI architecture where jupyternaut, personas, and router are distinct agents with their own responsibilities
2. **Multi-user access requires proper multiplexing** - The proxy should route MCP requests based on user identity and agent type
3. **Existing JupyterHub configuration supports this** - The `MCPExtensionApp` is already configured with `jupyter_ai_tools` and `jupyterlab_commands_toolkit` which are the core MCP tools used in this project
4. **Ecosystem integration** - The persona manager already provides MCP server models with identity headers (`X-Jupyter-Chat-Id`, `X-JupyterAI-Persona-Id`) that enable tracing tool calls back to personas

This design ensures that:

- Each agent maintains its own connection to the Jupyter Hub
- The proxy efficiently multiplexes connections without requiring changes to the existing agent architectures
- Multi-user access is handled through JupyterHub's authentication system
- The system remains open-source and flexible for future agent additions

---

## 9. Config Changes for Hermes-Agent, OpenClaw, and OpenPiBot

### Hermes-Agent

Hermes-Agent is the message routing layer that connects OpenWebUI webhooks to Jupyter AI agents. It acts as the bridge between the OpenWebUI event stream and the Jupyter AI router.

**Config changes needed:**

1. **Environment variables** (in `docker-compose.yml` or `.env`):
```yaml
hERMES_AGENT:
  environment:
    - JUPYTER_HUB_URL=http://jupyterhub:8000
    - JUPYTER_API_TOKEN=${JUPYTER_API_TOKEN}
    - MCP_PROXY_URL=http://agentgateway:8080/mcp
    - AGENT_ROUTER_URL=http://jupyter-ai-router:8081
    - OPENWEBUI_WEBHOOK_SECRET=${OPENWEBUI_WEBHOOK_SECRET}
```

2. **MCP client registration** - Hermes-Agent must register its MCP client with Agent Gateway:
```python
# hermes_agent/mcp_client.py
from mcp import ClientSession
from mcp.client.streamable_http import streamablehttp_client

async def create_mcp_session(user_id: str, agent_type: str):
    """Create an MCP session for a specific user and agent."""
    headers = {
        "X-OpenWebUI-User-ID": user_id,
        "X-JupyterAI-Agent-Type": agent_type,
        "Authorization": f"Bearer {os.getenv('JUPYTER_API_TOKEN')}"
    }
    async with streamablehttp_client(
        url="http://agentgateway:8080/mcp",
        headers=headers
    ) as (read, write, _):
        async with ClientSession(read, write) as session:
            await session.initialize()
            return session
```

3. **Dockerfile addition** for Hermes-Agent:
```dockerfile
# hermes-agent/Dockerfile
FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY . .
CMD ["python", "-m", "hermes_agent.main"]
```

### OpenClaw

OpenClaw is the container orchestration layer that manages Jupyter server lifecycle, kernel execution, and sandbox isolation for MCP tool calls.

**Config changes needed:**

1. **Docker Compose service** for OpenClaw:
```yaml
openclaw:
  build: ./openclaw
  container_name: openclaw
  environment:
    - JUPYTERHUB_URL=http://jupyterhub:8000
    - MCP_PROXY_URL=http://agentgateway:8080/mcp
    - DOCKER_SOCKET=/var/run/docker.sock
    - KERNEL_POOL_SIZE=10
  volumes:
    - /var/run/docker.sock:/var/run/docker.sock
  depends_on:
    - jupyterhub
    - agentgateway
```

2. **MCP tool execution config** - OpenClaw must forward kernel execution requests through Agent Gateway:
```yaml
# openclaw/config.yaml
openclaw:
  mcp:
    proxy_url: "http://agentgateway:8080/mcp"
    timeout_seconds: 60
    kernel_pools:
      python3:
        image: "jupyter/minimal-notebook:latest"
        max_kernels: 10
      julia:
        image: "jupyter/julia-notebook:latest"
        max_kernels: 5
  sandbox:
    network_mode: "bridge"
    memory_limit: "2g"
    cpu_limit: 2.0
```

3. **Python client** for MCP tool calls:
```python
# openclaw/mcp_executor.py
import asyncio
from mcp.client.streamable_http import streamablehttp_client
from mcp import ClientSession

class MCPToolExecutor:
    def __init__(self, proxy_url: str, user_id: str):
        self.proxy_url = proxy_url
        self.user_id = user_id
    
    async def execute_tool(self, tool_name: str, arguments: dict):
        headers = {"X-OpenWebUI-User-ID": self.user_id}
        async with streamablehttp_client(self.proxy_url, headers=headers) as (read, write, _):
            async with ClientSession(read, write) as session:
                await session.initialize()
                result = await session.call_tool(tool_name, arguments)
                return result
```

### OpenPiBot

OpenPiBot is the Docker-first bridge that connects OpenWebUI to the Jupyter AI ecosystem via webhook relay. It handles file downloads, container management, and MCP tool call forwarding.

**Config changes needed:**

1. **Docker Compose service** for OpenPiBot:
```yaml
openpibot:
  build: ./openpibot
  container_name: openpibot
  environment:
    - OPENWEBUI_URL=http://openwebui:3000
    - JUPYTERHUB_URL=http://jupyterhub:8000
    - MCP_PROXY_URL=http://agentgateway:8080/mcp
    - WEBHOOK_PORT=8082
    - DOCKER_SOCKET=/var/run/docker.sock
  volumes:
    - /var/run/docker.sock:/var/run/docker.sock
  ports:
    - "8082:8082"
  depends_on:
    - openwebui
    - jupyterhub
    - agentgateway
```

2. **Webhook handler config** - OpenPiBot must include identity headers when forwarding to Agent Gateway:
```python
# openpibot/webhook_handler.py
import httpx

WEBHOOK_HEADERS = {
    "X-OpenWebUI-User-ID": "{{USER_ID}}",
    "X-Jupyter-Chat-Id": "{{CHAT_ID}}",
    "X-JupyterAI-Persona-Id": "{{PERSONA_ID}}",
    "Authorization": "Bearer {{JUPYTER_API_TOKEN}}"
}

async def forward_to_mcp_proxy(payload: dict, user_id: str):
    headers = {
        "X-OpenWebUI-User-ID": user_id,
        "Content-Type": "application/json"
    }
    async with httpx.AsyncClient() as client:
        response = await client.post(
            "http://agentgateway:8080/mcp",
            json=payload,
            headers=headers,
            timeout=30.0
        )
        return response.json()
```

3. **Dockerfile** for OpenPiBot:
```dockerfile
# openpibot/Dockerfile
FROM python:3.11-slim
WORKDIR /app
RUN apt-get update && apt-get install -y docker.io
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY . .
EXPOSE 8082
CMD ["python", "-m", "openpibot.main"]
```

---

## 10. MCP Proxy Options: Detailed Comparison and Recommendation

### Available Open-Source MCP Proxies

| Proxy | License | Transport Support | Per-Client Virtualization | Auth Support | Operational Complexity | Best For |
|-------|---------|-------------------|---------------------------|--------------|------------------------|----------|
| **Agent Gateway** (kgateway-dev/agentgateway) | Apache-2.0 | stdio, SSE, Streamable HTTP | ✅ Built-in | JWT, API Key, OAuth, OIDC | Medium (K8s-native but standalone ok) | **Production multi-user with per-client isolation** |
| **mcpd-proxy** (Mozilla AI) | MIT / Apache-2.0 | stdio → Streamable HTTP | ❌ None | Basic token passthrough | Low (single binary) | Simple aggregation, dev environments |
| **sparfenyuk/mcp-proxy** | MIT | stdio ↔ SSE/HTTP bridge | ❌ None | None | Very Low | Transport bridging only |
| **FastMCP Proxy** (Python) | Apache-2.0 | Streamable HTTP | ❌ DIY | DIY | Low (Python library) | Embedding in custom agents |
| **MCP Gateway** (generic, e.g., Morph) | Varies | Varies | Varies | Varies | High | Enterprise governance |

### Detailed Analysis

#### **Agent Gateway** — **RECOMMENDED**

**Why it fits this project:**

1. **Per-client tool virtualization** — Each OpenWebUI user (via their agent) sees only their own JupyterHub tools. The `client_virtualization` config with `identity_header: X-OpenWebUI-User-ID` routes requests to the correct backend.

2. **Multi-user isolation** — Backend MCP servers are JupyterHub single-user instances (`user/alice/mcp`, `user/bob/mcp`). Agent Gateway routes based on the user identity header forwarded by Hermes-Agent/OpenPiBot.

3. **Tool namespacing** — `namespace_tools: true` prefixes tools with backend name (`jupyter-alice__read_notebook`), preventing collisions across users and agent types.

4. **Built-in authentication** — Supports JWT validation (issuer: OpenWebUI, audience: mcp-proxy) so only authenticated agents can reach backends.

5. **Multiple transport support** — JupyterHub MCP extension uses Streamable HTTP; other tools may use stdio. Agent Gateway handles both.

6. **Production-ready** — Rate limiting, timeouts, health checks, and policy engine built in.

**Configuration for this project:**
```yaml
# agentgateway-config.yaml (already in Section 3)
client_virtualization:
  enabled: true
  identity_header: X-OpenWebUI-User-ID
  namespace_tools: true
backends:
  - name: jupyter-alice
    url: http://jupyterhub:8000/user/alice/mcp
    transport: streamable-http
  - name: jupyter-bob
    url: http://jupyterhub:8000/user/bob/mcp
    transport: streamable-http
```

#### mcpd-proxy — Fallback Option

Use only if:
- You cannot run Agent Gateway (no K8s, limited ops capacity)
- You have a small, fixed set of backend MCP servers
- You accept handling per-user isolation entirely in JupyterHub + your agent layer

**Limitation:** No per-client virtualization. All users share the same tool namespace unless you run separate mcpd-proxy instances per user.

#### sparfenyuk/mcp-proxy — Transport Bridge Only

Only use as a **sidecar** to convert stdio MCP servers to Streamable HTTP before they enter Agent Gateway. Not a replacement for Agent Gateway.

#### FastMCP Proxy — Embedding Option

Use inside your **custom agent code** if you want to aggregate tools locally before calling Agent Gateway. Not a standalone proxy for this architecture.

### Recommendation Summary

| Requirement | Recommended Proxy |
|-------------|-------------------|
| Per-user tool isolation in multi-user JupyterHub | **Agent Gateway** |
| Per-agent tool namespacing (jupyternaut vs personas) | **Agent Gateway** |
| JWT auth from OpenWebUI → Agent Gateway → JupyterHub | **Agent Gateway** |
| Minimal ops, dev only, single user | mcpd-proxy |
| stdio → HTTP conversion for legacy MCP servers | sparfenyuk/mcp-proxy (sidecar) |
| Custom agent needs local tool aggregation | FastMCP Proxy (library) |

**Final verdict:** Deploy **Agent Gateway** as the central MCP proxy. Configure it with per-client virtualization keyed on `X-OpenWebUI-User-ID`. Run `jupyter-server-mcp` inside each JupyterHub single-user server. Hermes-Agent, OpenClaw, and OpenPiBot all forward the user identity header so Agent Gateway routes to the correct backend.
