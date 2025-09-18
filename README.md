# Building Modelcar Containers

You need to have your HuggingFaces token as `$HF_TOKEN` and you need to use repository slug from Hugging Faces to identify a model.

Execute following commands, if you are running on a remote machine it is a good idea to use `tmux`.

```
tmux
export HF_TOKEN="hf_..."
export MODEL_REPO="RedHatAI/gemma-3-27b-it-quantized.w8a8"
podman build --build-arg HF_TOKEN=$HF_TOKEN --build-arg MODEL_REPO=$MODEL_REPO -t <modelcar-container-name>:latest -f Containerfile --platform linux/amd64 --layers=false
```

Alternatively, you can split build and model download steps:

```
LOCAL_DIR=`pwd`/<model-download-dir> python download_model.py
podman build --build-arg LOCAL_DIR=<model-download-dir> -t <modelcar-container-name>:latest -f Containerfile.local --platform linux/amd64 --layers=false
```

## Deploy image to Quay

First, generate token (called encrypted password) in quay.io.
Next, login and push the images:

```
podman login quay.io
podman push <modelcar-container-name>:latest quay.io/dprod/<modelcar-container-name>:latest
podman push gemma3-4b-modelcar:latest quay.io/dprod/gemma3-4b-modelcar:latest
```

Once container is deployed, you might need to switch the repository to public in Quay UI so that it can be downloaded in OpenShift AI
without additional credentials setup.

## Podman Desktop Troubleshooting

You can perform following stops to run an alternative Podman machine. If you are building a large model, you might run into memory issues.
You need to have roughly **twice model size** memory so that you have large enough `/tmp` partition.

```
podman machine stop
podman build --build-arg HF_TOKEN=$HF_TOKEN -t <modelcar-container-name>:latest -f Containerfile --platform linux/amd64 --layers=false
podman machine init --cpus 8 --disk-size 200 --memory 64000 llm-builder
podman system connection default llm-builder-root
podman machine start llm-builder
```

## Podman Troubleshooting

If you run `podman` on RHEL, you can run into memory / disk spaces issues as well, however it is configured differently compared to Podman Desktop.
Check space availability using `df -H` and move your working directory where needed. You might also need to reconfigure Podman.

1. Cleanup instance where Podman is running

   ```
   mkdir -p /home/containers/storage
   chmod 1777 /home/containers
   chmod 1777 /home/containers/storage
   semanage fcontext -a -e /var/lib/containers/storage /home/containers/storage
   restorecon -R -v /home/containers/storage
   systemctl stop podman
   systemctl stop podman.socket
   systemctl stop podman.service
   rm -rf /var/lib/containers/storage
   ```

   If that does not work, you need to unmount:

   ```
   pkill -9 podman
   findmnt -rno TARGET,SOURCE | grep containers/storage
   mount | grep overlay | awk '{print $3}' | xargs -r umount -l
   rm -rf /var/lib/containers/storage
   ```

2. Edit `/etc/containers/storage.conf ` and make sure following content is included

   ```
   [storage]
   driver = "overlay"
   runroot = "/run/containers/storage"
   graphroot = "/home/containers/storage"

   [storage.options]
   mount_program = "/usr/bin/fuse-overlayfs"
   ```

3. Restart Podman

   ```
   systemctl start podman
   ```

## Deploy image to OpenShift AI

TBD

# References

[Build and deploy a ModelCar container in OpenShift AI](https://developers.redhat.com/articles/2025/01/30/build-and-deploy-modelcar-container-openshift-ai)
