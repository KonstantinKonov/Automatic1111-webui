FROM nvidia/cuda:12.8.0-runtime-ubuntu22.04

SHELL ["/bin/bash", "-lc"]
ENV DEBIAN_FRONTEND=noninteractive \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PYTHONDONTWRITEBYTECODE=1

# --- build args ---
ARG A1111_REPO=https://github.com/AUTOMATIC1111/stable-diffusion-webui.git
ARG A1111_REF=master
ARG TORCH_CHANNEL=nightly   # stable|nightly
ARG TORCH_VERSION=""        # e.g. "2.8.0" (optional for stable pin)
ARG TORCHVISION_VERSION=""  # e.g. "0.23.0"
ARG TORCHAUDIO_VERSION=""   # e.g. "2.8.0"
ARG EXTRA_PIP_PACKAGES=""   # e.g. "xformers"

# --- system deps ---
RUN set -euxo pipefail; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
      git ca-certificates curl wget python3 python3-venv python3-pip libgl1 libglib2.0-0 ffmpeg; \
    rm -rf /var/lib/apt/lists/*

# --- app user ---
RUN useradd -m -u 1000 -s /bin/bash app
WORKDIR /opt

# --- clone A1111 ---
RUN set -euxo pipefail; \
    git clone --depth 1 --branch "${A1111_REF}" "${A1111_REPO}" stable-diffusion-webui

WORKDIR /opt/stable-diffusion-webui

# --- venv ---
RUN set -euxo pipefail; \
    python3 -m venv /opt/venv; \
    /opt/venv/bin/python -m pip install -U pip setuptools wheel

ENV PATH="/opt/venv/bin:${PATH}"
ENV VENV_DIR=/opt/venv
ENV PYTHONUNBUFFERED=1
ENV STABLE_DIFFUSION_REPO=https://github.com/w-e-w/stablediffusion.git

# --- torch cu128 (separate expensive layer) ---
RUN set -euxo pipefail; \
    pip uninstall -y torch torchvision torchaudio xformers || true; \
    if [[ "${TORCH_CHANNEL}" == "stable" ]]; then \
      # stable cu128 from official PyTorch index
      if [[ -n "${TORCH_VERSION}" ]]; then \
        pip install -U \
          "torch==${TORCH_VERSION}" \
          "torchvision==${TORCHVISION_VERSION:-*}" \
          "torchaudio==${TORCHAUDIO_VERSION:-*}" \
          --index-url https://download.pytorch.org/whl/cu128; \
      else \
        pip install -U torch torchvision torchaudio \
          --index-url https://download.pytorch.org/whl/cu128; \
      fi; \
    else \
      # nightly cu128 
      pip install --pre -U torch torchvision torchaudio \
        --index-url https://download.pytorch.org/whl/nightly/cu128; \
    fi; \
    python -c "import torch; print('torch',torch.__version__); print('cuda',torch.version.cuda); print('arch_list',torch.cuda.get_arch_list())"

# --- install A1111 pinned requirements in build (prevents runtime pip + permission issues) ---
# requirements_versions.txt includes setuptools==69.5.1 pin. :contentReference[oaicite:4]{index=4}
RUN set -euxo pipefail; \
    pip install -r requirements_versions.txt --prefer-binary

# --- extra deps required by k-diffusion (clip) ---
RUN set -euxo pipefail; \
    pip install --no-build-isolation -U git+https://github.com/openai/CLIP.git

# --- optional extras in separate layer (fast rebuild when tweaking) ---
RUN set -euxo pipefail; \
    if [[ -n "${EXTRA_PIP_PACKAGES}" ]]; then \
      pip install -U ${EXTRA_PIP_PACKAGES}; \
    fi

# --- runtime: switch to non-root ---
RUN chown -R app:app /opt/stable-diffusion-webui /opt/venv
USER app

EXPOSE 7860

# WebUI flags. --skip-install prevents runtime pip install. :contentReference[oaicite:5]{index=5}
ENV COMMANDLINE_ARGS="--listen --port 7860 --api --skip-install"

CMD ["bash", "-lc", "python launch.py $COMMANDLINE_ARGS"]
