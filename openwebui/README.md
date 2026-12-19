# AI Server Stack

A comprehensive Docker Compose stack for running AI services including OpenWebUI, JupyterHub, OpenClaw, Hermes Agent, OpenPiBot, and supporting infrastructure.

This stack lives in the [hkphysics/ai-server](https://github.com/hkphysics/ai-server) repository and is designed to connect with [hkphysics/ai-backend](https://github.com/hkphysics/ai-backend), which provides the backend services it pairs with.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                        Traefik (HTTPS)                          │
│              Ports 80/443  •  Let's Encrypt ACME               │
└─────────────────────────────────────────────────────────────────┘
  │                    │                    │                    │
  ▼                    ▼                    ▼                    ▼
┌────────────┐    ┌───────────┐       ┌───────────┐        ┌──────────┐
│ OpenWebUI  │    │ JupyterHub│       │ OpenClaw  │        │ Hermes   │
│   :3000    │    │  :3002    │       │  :18789   │        │  :8642   │
└─────┬──────┘    └─────┬─────┘       └─────┬─────┘        └────┬─────┘
      │                 │                   │                   │
      └─────────────────┼───────────────────┼───────────────────┘
                        ▼                   ▼
               ┌─────────────────┐  ┌──────────────┐
               │     LiteLLM     │  │   SearXNG    │
               │    :4000        │  │   :8080      │
               │  (Model Router) │  │ (Web Search) │
               └────────┬────────┘  └──────┬───────┘
                        │                  │
        ┌───────────────┼──────────────────┘
        ▼               ▼
  ┌──────────────────┐    ┌──────────┐
  │   SSH Tunnel     │    │OpenPiBot │
  │ 11434 (Llama)    │    │ :11435   │
  │ 10100 (Magnitude) │    │          │
  └──────────────────┘    └──────────┘
```

## Services

| Service | Port | Description |
|---------|------|-------------|
| **Traefik** | 80/443 | Reverse proxy with automatic HTTPS via Let's Encrypt |
| **OpenWebUI** | 3000 | Primary web UI for AI chat, RAG, and agent interaction |
| **JupyterHub** | 3002 | Multi-user JupyterLab with OAuth authentication |
| **OpenClaw** | 18789 | Agent framework with browser, tools, and MCP support |
| **Hermes Agent** | 8642 | Lightweight agent gateway with tool calling |
| **OpenPiBot** | — | Local agent bridge for terminal/IDE integration (internal) |
| **Open Terminal** | — | Browser-based terminal attached to containers (internal) |
| **LiteLLM** | 4000 | Unified model gateway (OpenRouter, Poe, local Ollama, etc.) |
| **SearXNG** | — | Privacy-respecting metasearch engine (internal) |
| **Valkey** | — | Redis-compatible cache for SearXNG (internal) |
| **SSH Tunnel** | 11434, 10100 | Single SSH tunnel to remote endpoints (Llama :11434, Magnitude :10100) |

## Quick Start

### 1. Configure Environment

```bash
cp env.example .env
# Edit .env with your API keys, domain, OAuth credentials, etc.
```

Required variables:
- `DOMAIN` — Your domain (e.g., `hkphysics.hk`)
- `TRAEFIK_EMAIL` — Email for Let's Encrypt certificates
- `OPENROUTER_API_KEY` — OpenRouter API key for models
- `INTERNAL_API_KEY` — Shared secret for inter-service auth
- `OAUTH_CLIENT_ID` / `OAUTH_CLIENT_SECRET` — GitHub OAuth for JupyterHub
- `GITHUB_CLIENT_ID` / `GITHUB_CLIENT_SECRET` — GitHub OAuth for OpenWebUI
- `CLAWHUB_API_KEY` — For OpenClaw plugin installation
- `OPENID_PROVIDER_URL` — OIDC provider (e.g., GitHub Actions)

Optional variables (see `env.example` for full list):
- `OPENCLAW_TAG` — OpenClaw image tag (default: `slim`)
- `SEARXNG_VERSION` — SearXNG image tag
- `WEBUI_DOCKER_TAG` — OpenWebUI image tag
- `LLAMA_HOST` / `LLAMA_PORT` — SSH endpoint and remote Llama port (`llama_cpp/*`)
- `MAGNITUDE_PORT` — Remote Magnitude port over the same tunnel (`magnitude/*`)
- `SSH_TUNNEL_HOST` — Optional SSH endpoint override (defaults to `LLAMA_HOST`)

### 2. Start Core Stack

```bash
# Using Make (recommended)
make up

# Or directly with docker compose
docker compose up -d
```

This starts: Traefik, OpenWebUI, JupyterHub, LiteLLM, SearXNG, Valkey, OpenClaw, Hermes Agent, OpenPiBot, Open Terminal, and the SSH tunnel.

### 3. Optional Services

Only Traefik is gated by a Docker Compose profile; it is enabled by default
via `COMPOSE_PROFILES=traefik` in `.env`. To let another proxy own 80/443,
set `COMPOSE_PROFILES=` instead. Every other service (JupyterHub, OpenClaw,
OpenPiBot, Open Terminal, SSH tunnel) starts with the core stack.

Target individual services with the wildcard make targets (`make <verb>.<service>`):

```bash
make up.traefik        # Start Traefik
make up.jupyter        # Start JupyterHub
make up.openclaw       # Start OpenClaw
make up.openpibot      # Start OpenPiBot
make up.open-terminal  # Start Open Terminal
```

## Management Commands

The project includes a `Makefile` with convenient commands. Per-service
targets use a dot separator: `make <verb>.<service>`:

```bash
# Core
make up              # Start all services
make down            # Stop all services
make restart         # Restart all services
make logs            # Follow logs
make logs.tail       # Follow last 100 lines
make ps              # List containers
make health          # Show health status
make pull            # Pull latest images
make build           # Build images (follow with `make up`)
make build.nocache   # Build with no cache

# Per-service (wildcard = compose service name)
make up.openclaw     # Start OpenClaw
make logs.openclaw   # Follow OpenClaw logs
make exec.openclaw   # Shell into OpenClaw
make build.openclaw  # Rebuild OpenClaw

# Maintenance
make config          # Show resolved compose config
make env             # Show environment variables
make df              # Docker disk usage
make prune           # Prune Docker system
make prune.build     # Prune build cache
```

Service names: `traefik`, `jupyter`, `openwebui`, `openclaw`, `hermes-agent`,
`searxng-core`, `searxng-valkey`, `litellm`, `ssh-tunnel`, `openpibot`,
`open-terminal`. The Makefile has no volume targets; remove volumes with
`docker compose down -v` when needed.

## Configuration Details

### OpenWebUI

Connects to LiteLLM at `http://litellm:4000/v1`. Configure web search in Admin Settings:
- Web Search: **Enabled**
- Engine: **SearXNG**
- URL: `http://searxng-core:8080`
- Bypass embedding and retrieval: **True**
- Bypass web loader: **True**

### JupyterHub

OAuth authentication via GitHub (default) or Google. Configured via environment variables:
- `JUPYTERHUB_AUTHENTICATOR_CLASS` — `oauthenticator.github.LocalGitHubOAuthenticator` or `oauthenticator.google.LocalGoogleOAuthenticator`
- `ADMIN_USERS` — Comma-separated list of admin emails
- `ALLOWED_USERS` — Comma-separated list of allowed emails

Includes MCP server extension exposing:
- File system operations
- Notebook operations
- Git operations
- JupyterLab commands

### LiteLLM

Model gateway with configured models in `config/litellm_config.yml`:
- **openclaw** → OpenClaw gateway
- **hermes-agent** → Hermes Agent gateway
- **openrouter/free** — OpenRouter free tier
- **openrouter/auto** — OpenRouter auto router
- Rate-limited OpenRouter pool models (`laguna-m.1:free`, `north-mini-code:free`, `gpt-oss-120b:free`, `qwen3-next-80b-a3b-instruct:free`)
- **llama_cpp/** — Remote Llama via SSH tunnel (local :11434)
- **magnitude/** — Remote Magnitude via SSH tunnel (local :10100)
- **poe/claude-sonnet-5**, **poe/grok-4.5** — Poe models

### OpenClaw

Pre-configured with:
- Ollama provider pointing to local tunnel (`host.docker.internal:11434`)
- OpenRouter provider
- Browser automation (Chromium headless)
- SearXNG web search plugin
- Extensive skill modules (Google Maps, Baidu, Zotero, scientific tools, etc.)

Initialize config:
```bash
make up.openclaw
docker compose run -ti --rm --remove-orphans openclaw openclaw configure
```

### SearXNG

Configured via `config/searxng-settings.yml`. Uses Valkey for caching.

### Traefik

Automatic HTTPS with Let's Encrypt. Dashboard available at `https://traefik.${DOMAIN}` (secured).

Certificate storage in `./letsencrypt/acme.json`.

## Volumes

Persistent data stored in Docker volumes:
- `openwebui-data` — OpenWebUI database and uploads
- `hermes-agent-data` — Hermes Agent data
- `core-data` — SearXNG cache
- `valkey-data` — Valkey/Redis data
- `openclaw-data` — OpenClaw workspace and config
- `jupyter-data` — JupyterHub user home directories
- `openpibot-data` — OpenPiBot data
- `open-terminal-data` — Open Terminal user data

## SSH Tunnel

A single `ssh-tunnel` service carries the remote endpoints over one
SSH connection (autossh keeps it alive and retries on failure):
- **Llama** — `LLAMA_PORT` on the tunnel host, exposed locally on port 11434 (`llama_cpp/*` in LiteLLM)
- **Magnitude** — `MAGNITUDE_PORT` on the same tunnel host, exposed locally on port 10100 (`magnitude/*` in LiteLLM)

The tunnel host is `SSH_TUNNEL_HOST` (defaults to `LLAMA_HOST`); both remote
services must be reachable from that host at `localhost`. Forward specs live
in the `FORWARDS` env var (`localport:targethost:targetport` pairs).

Requires SSH key authentication to the remote host (keys mounted from `~/.ssh`).

## Development

### Rebuilding Images

```bash
# Rebuild specific service
docker compose build openclaw
docker compose build hermes-agent
docker compose build jupyter

# Rebuild all with no cache
make build.nocache
```

### Adding OpenClaw Skills

Edit `scripts/install-openclaw.sh` to add modules to the `modules` array or `gh_modules` list, then rebuild:

```bash
docker compose build openclaw
docker compose up -d openclaw
```

### Updating OpenWebUI

Change `WEBUI_DOCKER_TAG` in `.env` (default: `main`):
```bash
WEBUI_DOCKER_TAG=main
# or pin to version:
WEBUI_DOCKER_TAG=0.5.12
```
Then `make pull && make up`.

## Troubleshooting

### Traefik not getting certificates
- Ensure `TRAEFIK_EMAIL` is set in `.env`
- Check DNS resolves `ai.${DOMAIN}`, `compute.${DOMAIN}` to this server
- Ports 80/443 must be accessible from internet

### JupyterHub OAuth fails
- Verify `OAUTH_CALLBACK_URL` matches GitHub OAuth app settings
- Check `OAUTH_CLIENT_ID` / `OAUTH_CLIENT_SECRET`

### OpenClaw build fails
- Check `CLAWHUB_API_KEY` is valid
- Build logs: `docker compose logs openclaw`

### SSH tunnel not connecting
- Verify SSH keys in `~/.ssh` have access to `${LLAMA_HOST}` (or `SSH_TUNNEL_HOST`)
- Check `LLAMA_HOST`, `LLAMA_PORT`, `MAGNITUDE_PORT` in `.env`
- Logs: `docker compose logs ssh-tunnel`

### View logs
```bash
make logs              # All services
make logs.traefik      # Traefik only
make logs.jupyter      # JupyterHub only
make logs.openclaw     # OpenClaw only
```

## File Structure

```
.
├── compose.yml              # Main Docker Compose file
├── .env                     # Environment variables (gitignored)
├── env.example              # Template for .env
├── Makefile                 # Management commands
├── docker/
│   ├── Dockerfile.jupyter      # JupyterHub image
│   ├── Dockerfile.hermes       # Hermes Agent image
│   ├── Dockerfile.openclaw     # OpenClaw image
│   └── Dockerfile.ssh-tunnel   # Multi-port SSH tunnel image
├── scripts/
│   ├── install-common.sh    # Shared install functions
│   ├── install-hermes.sh    # Hermes post-install
│   ├── install-openclaw.sh  # OpenClaw post-install
│   ├── jupyterhub-add-user  # Add a JupyterHub user
│   ├── nodesource.sh        # Node.js setup
│   └── ssh-tunnel.sh        # Tunnel entrypoint (autossh + FORWARDS)
├── config/
│   ├── jupyterhub_config.py # JupyterHub configuration
│   ├── jupyterhub-admin     # sudoers rule for the jupyterhub-admin group
│   ├── litellm_config.yml   # LiteLLM model definitions
│   ├── requirements.txt     # Python deps for Jupyter
│   ├── traefik.yml          # Traefik static config
│   └── searxng-settings.yml # SearXNG settings
├── docs/
│   └── mcp_proxy_design.md  # MCP proxy architecture doc
├── CHANGELOG.md             # Build optimization history
└── letsencrypt/             # ACME certificates (auto-created)
```

## License

Internal project — HK Physics.