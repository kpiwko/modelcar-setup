import os
from huggingface_hub import hf_hub_download

# Download a single GGUF file from a HuggingFace repository.
# Uses hf_hub_download (single file) instead of snapshot_download to avoid
# pulling all quantization variants from the repo (which can total 100+ GB).
model_repo = os.getenv("MODEL_REPO", "unsloth/Qwen3.5-35B-A3B-GGUF")
model_file = os.getenv("MODEL_FILE", "Qwen3.5-35B-A3B-Q4_K_M.gguf")
download_dir = os.getenv("LOCAL_DIR", "/models")

hf_hub_download(
    repo_id=model_repo,
    filename=model_file,
    local_dir=download_dir,
    token=os.getenv("HF_TOKEN"),
)
