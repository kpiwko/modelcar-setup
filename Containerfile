FROM registry.access.redhat.com/ubi9/python-311:latest as base

USER root

ARG MODEL_REPO=RedHatAI/gemma-3-27b-it-FP8-dynamic
ARG HF_TOKEN

ENV MODEL_REPO=${MODEL_REPO}
ENV HF_TOKEN=${HF_TOKEN}

RUN pip install huggingface-hub

COPY download_model.py .

# avoid issues with /tmp being too small
RUN --mount=type=cache,target=/tmp \
    TMPDIR=/tmp python download_model.py

FROM registry.access.redhat.com/ubi9/ubi-micro:9.4

COPY --from=base /models /models

USER 1001
