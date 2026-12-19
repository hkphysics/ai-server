# AI Server Stack

A comprehensive Docker Compose stack for running AI services including OpenWebUI, JupyterHub, OpenClaw, Hermes Agent, OpenPiBot, and supporting infrastructure.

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
  ┌──────────┐    ┌──────────┐    ┌──────────┐
  │  Llama   │    │ Strata   │    │OpenPiBot │
  │ :11434   │    │ :11600   │    │ :11435   │
  │ (SSH)    │    │ (SSH)    │    │          │
  └──────────┘    └──────────┘    └──────────┘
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
| **Llama** | 11434 | SSH tunnel to remote Ollama instance |
| **Strata** | 11600 | SSH tunnel to second remote Ollama instance |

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
- `LLAMA_HOST` / `LLAMA_PORT` — Remote Ollama for Llama tunnel
- `STRATA_HOST` / `STRATA_PORT` — Remote Ollama for Strata tunnel

### 2. Start Core Stack

```bash
# Using Make (recommended)
make up

# Or directly with docker compose
docker compose up -d
```

This starts: Traefik, OpenWebUI, JupyterHub, LiteLLM, SearXNG, Valkey, OpenClaw, Hermes Agent, OpenPiBot, Open Terminal, and SSH tunnels.

### 3. Enable Optional Profiles

Services are gated by Docker Compose profiles. Enable with `--profile` or set `COMPOSE_PROFILES` in `.env`:

```bash
# Traefik (HTTPS proxy) - enabled by default via COMPOSE_PROFILES=traefik
make traefik:up

# JupyterHub
make jupyter:up

# OpenClaw
make openclaw:up

# OpenPiBot
make openpibot:up

# Open Terminal
make terminal:up
```

## Management Commands

The project includes a `Makefile` and `package.json` with convenient commands:

```bash
# Core
make up              # Start all services
make down            # Stop all services
make restart         # Restart all services
make logs            # Follow logs
make logs:tail       # Follow last 100 lines
make ps              # List containers
make health          # Show health status
make pull            # Pull latest images
make build           # Build images
make up:build        # Build and start

# Profiles
make traefik:up      # Start Traefik
make jupyter:up      # Start JupyterHub
make openclaw:up     # Start OpenClaw
make openpibot:up    # Start OpenPiBot
make terminal:up     # Start Open Terminal

# Debugging
make exec:openclaw   # Shell into OpenClaw
make exec:jupyter    # Shell into JupyterHub
make exec:openpibot  # Shell into OpenPiBot
make exec:terminal   # Shell into Open Terminal
make config          # Show resolved compose config
make env             # Show environment variables

# Cleanup
make down:volumes    # Stop and remove volumes
make down:remove-orphans  # Remove orphaned containers
make prune           # Prune Docker system
```

Equivalent `npm` scripts available: `npm run up`, `npm run logs`, etc.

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
- **llama_chat/** — Remote Llama via SSH tunnel
- **strata/** — Remote Strata via SSH tunnel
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
make openclaw:up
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

## SSH Tunnels

The stack includes SSH tunnels for remote Ollama instances:
- **Llama** — Connects to `${LLAMA_HOST}:${LLAMA_PORT}` (default 11434), exposed locally on port 11434
- **Strata** — Connects to `${STRATA_HOST}:${STRATA_PORT}` (default 11434), exposed locally on port 11600

Requires SSH key authentication to remote hosts (keys mounted from `~/.ssh`).

## Development

### Rebuilding Images

```bash
# Rebuild specific service
docker compose build openclaw
docker compose build hermes-agent
docker compose build jupyter

# Rebuild all with no cache
make build:no-cache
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

### SSH tunnels not connecting
- Verify SSH keys in `~/.ssh` have access to `${LLAMA_HOST}` / `${STRATA_HOST}`
- Check `LLAMA_HOST`, `LLAMA_PORT`, `STRATA_HOST`, `STRATA_PORT` in `.env`

### View logs
```bash
make logs              # All services
make traefik:logs      # Traefik only
make jupyter:logs      # JupyterHub only
make openclaw:logs     # OpenClaw only
```

## File Structure

```
.
├── compose.yml              # Main Docker Compose file
├── .env                     # Environment variables (gitignored)
├── env.example              # Template for .env
├── Makefile                 # Management commands
├── package.json             # npm scripts (alternative to Make)
├── docker/
│   ├── Dockerfile.jupyter    # JupyterHub image
│   ├── Dockerfile.hermes     # Hermes Agent image
│   └── Dockerfile.openclaw   # OpenClaw image
├── scripts/
│   ├── install-common.sh    # Shared install functions
│   ├── install-hermes.sh    # Hermes post-install
│   ├── install-openclaw.sh  # OpenClaw post-install
│   └── nodesource.sh        # Node.js setup
├── config/
│   ├── jupyterhub_config.py # JupyterHub configuration
│   ├── litellm_config.yml   # LiteLLM model definitions
│   ├── traefik.yml          # Traefik static config
│   └── searxng-settings.yml # SearXNG settings
├── docs/
│   └── mcp_proxy_design.md  # MCP proxy architecture doc
├── requirements.txt         # Python deps for Jupyter
├── CHANGELOG.md             # Build optimization history
├── LICENSE                  # Internal project — HK Physics.
└── letsencrypt/             # ACME certificates (auto-created)
```

## License

Internal project — HK Physics.