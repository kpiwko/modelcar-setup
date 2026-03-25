FROM registry.access.redhat.com/ubi9/python-312:latest AS base

USER root

ARG MODEL_REPO=RedHatAI/gemma-3-27b-it-FP8-dynamic
ARG HF_TOKEN

ENV MODEL_REPO=${MODEL_REPO}
ENV HF_TOKEN=${HF_TOKEN}

RUN pip install huggingface-hub

COPY download_model.py .

# avoid issues with /tmp being too small
# HF_HOME must also point to the cache mount, otherwise huggingface_hub
# downloads blobs to ~/.cache/huggingface (overlay layer) AND /models,
# effectively doubling disk usage during build
RUN --mount=type=cache,target=/tmp \
    TMPDIR=/tmp HF_HOME=/tmp python download_model.py

FROM registry.access.redhat.com/ubi9/ubi-micro:9.4

COPY --from=base /models /models

USER 1001
