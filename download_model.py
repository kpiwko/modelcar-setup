import os
from huggingface_hub import snapshot_download

# Specify the Hugging Face repository containing the model
# Can be overridden by setting MODEL_REPO environment variable
model_repo = os.getenv("MODEL_REPO", "RedHatAI/gemma-3-27b-it-quantized.w8a8")
# Specify the local directory to download the model to
# Modify if you want to call this script directly, not from container
download_dir = os.getenv("LOCAL_DIR", "/models")
# download the model
snapshot_download(
    repo_id=model_repo,
    local_dir=download_dir,
    allow_patterns=["*.safetensors", "*.json", "*.txt"],
    token=os.getenv("HF_TOKEN"),
)
