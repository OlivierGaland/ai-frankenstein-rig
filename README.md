# ai-frankenstein-rig — Multi-GPU Local LLM Inference Server for poor men

Documentation and deployment configuration for a budget multi-GPU home AI rig running **vLLM** and **Open WebUI** via Docker.

![ai-frankenstein-rig](docs/rig.jpg)

*It's alive! 5× RTX 3060 Ti on a mining board, powered by a recycled server PSU.*

## Hardware Specifications

| Component | Details |
| :--- | :--- |
| **CPU** | Intel Xeon E5-2630 v2 (6C / 12T, Ivy Bridge-EP, LGA 2011) |
| **Motherboard** | BTC-79X5 family (having 5 PCIe x8 slot) with 32 GB memory ECC Ram single stick|
| **GPUs** | 5× NVIDIA GeForce RTX 3060 Ti (8 GB VRAM each — **40 GB total**) |
| **Interconnect** | PCIe 3.0 x8 (no NVLink), Bus IDs `01:00.0` – `05:00.0` |
| **Storage** | 220 GB msata SSD |
| **Shared Memory** | 16 GB `/dev/shm` (`tmpfs` / `ipc: host`) |
| **Cost** | $1500 : $1200 for GPUs (5x 3060 Ti) + $300 everything else |
| **Power** | ~150 W idle, ~600 W during LLM inference (measured at the wall with pl set to 120W for all GPUs) |


> **GPU choice:** the RTX 3060 Ti cards were simply what I had available for testing.
> RTX 3060 **12 GB** cards would give 50% more VRAM (60 GB total instead of 40 GB,
> 48 GB instead of 32 GB for the 4-GPU service), allowing larger models or longer
> context, at the cost of ~20% less memory bandwidth (360 vs 448 GB/s) and fewer
> CUDA cores (3,584 vs 4,864). This configuration has not been tested.

## Services & GPU Allocation

| Service | Container | GPUs | Served Model Name | Model | Port (Host → Container) | Max Context |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `vllm-main` | `vllm-main-4gpu` | `0, 1, 2, 3` (`TP=4`) | `main` | `cyankiwi/Qwen3.8-27B-AWQ-INT4` | `172.16.0.20:8000 → 8000` | `57344` |
| `vllm-small` | `vllm-small-1gpu` | `4` (`TP=1`) | `small` | `Qwen/Qwen3-8B-AWQ` | `172.16.0.20:8001 → 8000` | `16384` |
| `open-webui` | `open-webui` | — | — | Frontend UI | `3000 → 8080` | — |

## Performance (single request, generation throughput)
| Service | Model | GPUs | Speed |
| :--- | :--- | :--- | :--- |
| `main` | Qwen3.8-27B AWQ INT4 | 4× RTX 3060 Ti | ~40 tok/s |
| `small` | Qwen3-8B AWQ | 1× RTX 3060 Ti | ~60 tok/s |

### Key Engine Tuning

* **`vllm-main` (4× RTX 3060 Ti, PCIe 3.0 x8):**
  * `NCCL_P2P_DISABLE=1`, `NCCL_IB_DISABLE=1`, `--disable-custom-all-reduce` for stable multi-GPU communication without NVLink.
  * `--kv-cache-memory=2300000000` with `--kv-cache-dtype=fp8`, `--enable-prefix-caching`, and `--enable-chunked-prefill`.
  * `--max-num-seqs=1`, `--max-num-batched-tokens=512`, `--limit-mm-per-prompt={"image":0,"video":0}` (text-only budget).
  * Reasoning & tool calling enabled: `--reasoning-parser=qwen3`, `--enable-auto-tool-choice`, `--tool-call-parser=qwen3_coder`.
* **`vllm-small` (1× RTX 3060 Ti):**
  * `--quantization=awq_marlin`, `--kv-cache-memory=1250000000`, `--kv-cache-dtype=fp8`, `--enable-prefix-caching`.
  * `--max-num-seqs=1`, `--max-num-batched-tokens=1024`.
  * Reasoning & tool calling enabled: `--reasoning-parser=qwen3`, `--enable-auto-tool-choice`, `--tool-call-parser=qwen3_coder`.
* **Separate vLLM caches:** `/home/<user>/.cache/vllm` for `vllm-main` and `/home/<user>/.cache/vllm-small` for `vllm-small` to avoid compile-cache conflicts, while sharing `/home/<user>/.cache/huggingface`.
* **Reasoning budget:** Qwen3.8 defaults to `xhigh` reasoning, which can consume all of `max_tokens`. Set `"chat_template_kwargs": {"reasoning_effort": "low"}` per request.

---

## OS & Software Stack

* **OS:** Ubuntu Linux (64-bit) 24.04.5 LTS
* **NVIDIA Driver:** `595.112.07` (Host reports **CUDA Version: 13.2**)
* **Container Engine:** Docker + Docker Compose + NVIDIA Container Toolkit (29.10.2 + 5.8.1 + 1.20.3)
* **Inference Engine:** `vllm/vllm-openai:latest` 0.35.0
* **Frontend:** `ghcr.io/open-webui/open-webui:main` v0.14.2

---

## Repository Contents

* `README.md` — Rig specs, OS setup, architecture, and troubleshooting notes
* `Dockerfile` — Custom container image definition (if applicable)
* `docker-compose.yml` — Production multi-container deployment (`vllm-main`, `vllm-small`, `open-webui`)

---

## Installation & Setup

### 1. OS & NVIDIA Drivers

Install the NVIDIA driver and verify all 5 GPUs are detected:

```bash
nvidia-smi
```

Verify that persistence mode is enabled and all 5 RTX 3060 Ti cards (`0` to `4`) show up properly.

### 2. Docker & NVIDIA Container Toolkit

Install Docker Engine, Docker Compose plugin, and the NVIDIA Container Toolkit so containers can access the GPUs:

```bash
# Verify GPU passthrough inside Docker
docker run --rm --gpus all nvidia/cuda:12.6.0-base-ubuntu24.04 nvidia-smi
```

### 3. Deploy the Stack

Clone this repository and launch the services:

```bash
git clone https://github.com/<your-username>/<your-repo>.git
cd <your-repo>

# Optional: clean previous vLLM compile caches (preserves downloaded Hugging Face models)
rm -rf ~/.cache/vllm ~/.cache/vllm-small /tmp/vllm_*

# Start services
docker compose config -q && docker compose up -d --force-recreate
```

Follow the startup logs:

```bash
docker compose logs -f
```

### 4. Endpoints

* **Open WebUI:** `http://<host-ip>:3000` (authentication enabled, Ollama disabled)
* **`vllm-main` API (`main`):** `http://172.16.0.20:8000/v1`
* **`vllm-small` API (`small`):** `http://172.16.0.20:8001/v1`

Quick health check:

```bash
curl http://172.16.0.20:8000/v1/models
curl http://172.16.0.20:8001/v1/models
```

---

## Key Gotchas & Notes

* **No NVLink / PCIe 3.0 x8:** Always set `NCCL_P2P_DISABLE=1`, `NCCL_IB_DISABLE=1`, and `--disable-custom-all-reduce` for `TP=4` on this platform.
* **Docker GPU Indexing:** When isolating GPUs via `device_ids` in Docker Compose (e.g., `device_ids: ['4']`), **do not** also set `CUDA_VISIBLE_DEVICES: "4"`. Inside the container, the injected GPU is exposed at local index `0`; mismatching the two triggers `NVMLError_InvalidArgument`.
* **Shared Memory & IPC:** Keep `ipc: host` on both vLLM services.
* **Explicit KV Cache Budgets:** On 8 GB cards, explicitly bounding `--kv-cache-memory`, using `--kv-cache-dtype=fp8` and setting `--max-num-seqs=1` helps fit long contexts without OOM (configured: `57344` on 4×8 GB, `16384` on 1×8 GB).
* **Headroom on `vllm-main`:** vLLM reports a KV cache of 223,004 tokens, i.e. 3.89× the configured 57,344. A larger `--max-model-len` (up to ~200k) should fit, but this is untested.
* **Healthchecks:** `start_period` is set generously (`600s` for `vllm-main`, `300s` for `vllm-small`) to allow model loading and warmup on PCIe 3.0.
