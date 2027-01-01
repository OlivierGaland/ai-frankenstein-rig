# LLM and image generation stacks

Only one stack runs at a time, as they share the GPUs.

## Stacks

| File | Content | Access |
|---|---|---|
| `docker-compose.regular.chatbot.yml` | vLLM (2 models) + Open WebUI | WebUI `:3000`, API `:8000` and `:8001` |
| `docker-compose.abliterated.chatbot.yml` | Same, with abliterated models | Same |
| `docker-compose.image.generator.yml` | SwarmUI + ComfyUI | `:7801` |

Chatbot ports and models are set in `.env`. The APIs and SwarmUI listen on `BIND_IP`, Open WebUI on all interfaces.

## Start or switch stacks

```bash
./start-stack.sh
```

The script lists the `docker-compose.*.yml` files, stops the running stack, points the `docker-compose.yml` symlink to your choice, then starts it.

## Stop

```bash
./stop-stack.sh
```

Volumes and models are kept. A stack left running restarts with the machine (`restart: unless-stopped`).

## Monitor

```bash
docker compose ps
docker compose logs -f
```

### Portainer (optional web UI)

[Portainer](https://docs.portainer.io/) shows containers, logs and resource usage in the browser. It runs outside the stacks, so switching stacks does not stop it.

```bash
docker volume create portainer_data
docker run -d --name portainer --restart=always \
  -p <BIND_IP>:9443:9443 \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v portainer_data:/data \
  portainer/portainer-ce:lts
```

Open `https://<BIND_IP>:9443` (self-signed certificate) and create the admin account right away. Access to the Docker socket gives root-level control of the host: keep it on a trusted network. Keep using the scripts to start and switch stacks.

## Add a stack

Create `docker-compose.<name>.yml` in this directory: `start-stack.sh` lists it automatically. Put its variables in `.env`. Never commit secrets.

## Image generator

- The first start builds the image from GitHub, then the web installer sets up ComfyUI.
- Models and images are stored in `/home/<APP_USER>/swarmui/`.
- Multi-GPU: list the cards in `device_ids`, then add one backend per GPU in *Server → Backends*. With 32 GB of RAM, stay at 3.
- Update SwarmUI:

```bash
docker compose -f docker-compose.image.generator.yml build --no-cache
```
