# WebUI Models (Ollama + Open WebUI + Automatic1111)

This project runs three services via Docker Compose:

- `ollama` (LLM backend)
- `open-webui` (UI for Ollama)
- `automatic1111` (Stable Diffusion WebUI)

## Requirements

- Docker + Docker Compose
- NVIDIA GPU with drivers + NVIDIA Container Toolkit

## Quick start

```bash
docker compose up --build -d
```

Services:

- Open WebUI: `http://localhost:3000`
- Automatic1111: `http://localhost:7860`
- Ollama API: `http://localhost:11434`

Ports can be changed via `.env`:

```
OLLAMA_PORT=11434
WEBUI_PORT=3000
A1111_PORT=7860
```

## Permissions (host volumes)

Automatic1111 runs as UID `1000`. If you mount host directories, they must be writable.

```bash
mkdir -p sd-models
sudo chown -R 1000:1000 sd-models
```

Fix output permissions inside the container:

```bash
docker compose exec -u root automatic1111 \
  chown -R 1000:1000 /opt/stable-diffusion-webui/outputs
```

## Models

Place `.safetensors` or `.ckpt` models into:

```
./sd-models/Stable-diffusion/
```

Automatic1111 will pick them up on reload.

## First run notes

First start can take a while: repositories are cloned and the base model is downloaded.
