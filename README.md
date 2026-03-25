# Building Modelcar Containers

A ModelCar container packages model weights into an OCI image so that KServe can pull and
mount the model directly — no S3 bucket or PVC required.

## Which files to use

| Model format | Download script | Containerfile |
|---|---|---|
| Safetensors (most HuggingFace models) | `download_model.py` | `Containerfile` |
| Safetensors, pre-downloaded locally | — | `Containerfile.local` |
| GGUF (single quantized file) | `download_model_gguf.py` | `Containerfile.gguf` |

## Prerequisites

- `$HF_TOKEN` — your HuggingFace access token (create at huggingface.co → Settings → Access Tokens)
- `podman` installed and running
- Disk space: roughly **3× model size** free (download + image layers + podman working space)
- RAM: any modern machine is sufficient — downloads stream to disk

If you are building on a remote machine, run everything inside `tmux` so the build
survives connection drops.

---

## Build: Safetensors model

```bash
export HF_TOKEN="hf_..."
export MODEL_REPO="RedHatAI/gemma-3-27b-it-quantized.w8a8"
export IMAGE_NAME="gemma-3-27b-modelcar"

podman build \
  --build-arg HF_TOKEN=$HF_TOKEN \
  --build-arg MODEL_REPO=$MODEL_REPO \
  -t ${IMAGE_NAME}:latest \
  -f Containerfile \
  --platform linux/amd64 \
  --layers=false
```

### Alternative: download first, then build locally

Useful when you want to inspect the files before packaging, reuse a previously downloaded
model, or when the build environment has no outbound internet access.

```bash
# Download the model to ./models (requires uv)
uvx --from huggingface_hub hf download $MODEL_REPO \
  --include "*.safetensors" \
  --include "*.json" \
  --include "*.txt" \
  --local-dir ./models \
  --token $HF_TOKEN

podman build \
  --build-arg LOCAL_DIR=models \
  -t ${IMAGE_NAME}:latest \
  -f Containerfile.local \
  --platform linux/amd64 \
  --layers=false
```

---

## Build: GGUF model

GGUF repos (e.g. `unsloth/*-GGUF`) contain many quantization variants that together can
exceed 100 GB. `Containerfile.gguf` downloads only the single file you specify.

```bash
export HF_TOKEN="hf_..."
export MODEL_REPO="unsloth/Qwen3.5-35B-A3B-GGUF"
export MODEL_FILE="Qwen3.5-35B-A3B-Q4_K_M.gguf"
export IMAGE_NAME="qwen35-35b-a3b-q4km-modelcar"

podman build \
  --build-arg HF_TOKEN=$HF_TOKEN \
  --build-arg MODEL_REPO=$MODEL_REPO \
  --build-arg MODEL_FILE=$MODEL_FILE \
  -t ${IMAGE_NAME}:latest \
  -f Containerfile.gguf \
  --platform linux/amd64 \
  --layers=false
```

---

## Verify the image locally

Before spending time on a 20+ GB push, confirm the model file landed in the right place:

```bash
podman run --rm ${IMAGE_NAME}:latest ls -lh /models/
```

You should see your model file(s) under `/models/`.

---

## Push to Quay

First, generate an encrypted password (robot account token) in the Quay UI, then:

```bash
podman login quay.io

podman push ${IMAGE_NAME}:latest quay.io/dprod/${IMAGE_NAME}:latest
```

After the push completes, **set the repository to Public** in the Quay UI
(`quay.io/dprod/<image>` → Settings → Repository Visibility → Make Public) so that
KServe can pull it without additional credentials.

### Pin the image digest (recommended)

Using a digest instead of `:latest` in your GitOps values file ensures the exact model
weights are always used:

```bash
podman inspect quay.io/dprod/${IMAGE_NAME}:latest --format '{{.Digest}}'
# example output: sha256:abc123...

# Then in your values file use:
# sourceUri: "oci://quay.io/dprod/<image>@sha256:abc123..."
```

---

## Deploy to OpenShift AI via GitOps

Model deployment is managed via ArgoCD in the
[genaidemo25-gitops](https://github.com/red-hat-data-services/genaidemo25-gitops) repository.
Add or update a values file under `shared-cluster/deploy-model/` and reference the pushed
image in `sourceUri`.

---

## Troubleshooting: Podman Desktop (macOS)

If you hit disk or memory issues on macOS, create a dedicated Podman machine with more
resources. Stop the current machine first, then create and start the new one:

```bash
podman machine stop

podman machine init --cpus 8 --disk-size 200 --memory 64000 llm-builder
podman machine start llm-builder
podman system connection default llm-builder-root
```

Then re-run your `podman build` command. The `--disk-size 200` (GB) gives enough room
for a 20–30 GB model image.

---

## Troubleshooting: Podman on RHEL

On RHEL, Podman stores images under `/var/lib/containers/storage` which may be on a
small partition. Check free space with `df -H` and relocate storage if needed.

### 1. Relocate container storage

```bash
mkdir -p /home/containers/storage
chmod 1777 /home/containers /home/containers/storage
semanage fcontext -a -e /var/lib/containers/storage /home/containers/storage
restorecon -R -v /home/containers/storage

systemctl stop podman podman.socket podman.service
rm -rf /var/lib/containers/storage
```

If that fails due to busy mounts:

```bash
pkill -9 podman
mount | grep overlay | awk '{print $3}' | xargs -r umount -l
rm -rf /var/lib/containers/storage
```

### 2. Edit `/etc/containers/storage.conf`

```toml
[storage]
driver = "overlay"
runroot = "/run/containers/storage"
graphroot = "/home/containers/storage"

[storage.options]
mount_program = "/usr/bin/fuse-overlayfs"
```

### 3. Restart Podman

```bash
systemctl start podman
```

---

## References

- [Build and deploy a ModelCar container in OpenShift AI](https://developers.redhat.com/articles/2025/01/30/build-and-deploy-modelcar-container-openshift-ai)
