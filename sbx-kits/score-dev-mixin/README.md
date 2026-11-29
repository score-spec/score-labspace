# Score kit for Docker Sandboxes

`docker.io/scorespec/score-dev-mixin`

A [Sandbox Kit](https://github.com/docker/sandbox-kit-spec) (mixin) that adds the [Score](https://score.dev) tools to any [Docker Sandbox](https://docs.docker.com/ai/sandboxes/), with or without an agent:

- [`score-compose`](https://github.com/score-spec/score-compose), to deploy a `score.yaml` file to the sandbox's own Docker engine;
- [`score-k8s`](https://github.com/score-spec/score-k8s), with `kind`, `kubectl` and `helm`, to deploy it to a Kind cluster running in the sandbox.

Every build installs the latest release of each tool. The kit is published on every push to `main`, as `:latest`.

## Run it

From the folder of your project (`sbx run` mounts the current folder as the workspace), add the kit to an agent:

```bash
sbx run claude --kit docker.io/scorespec/score-dev-mixin:latest
```

Or to a plain shell, without an agent:

```bash
sbx run shell --kit docker.io/scorespec/score-dev-mixin:latest
```

Then, in the sandbox:

```bash
score-compose init
score-compose generate score.yaml
docker compose up -d
```

```bash
kind create cluster
score-k8s init
score-k8s generate score.yaml
kubectl apply -f manifests.yaml
```

## What the kit sets up

- **Port `8080`**: the workload deployed with `score-compose` listens on it (`http://<dns>.localhost:8080`, the default `route` provisioner). `sbx` picks the host port (`sbx port ls <name>`); add `-p 8080:8080` to open the same URL from your own web browser.
- **Network access**: Docker Hub (the Kind node image and the workloads' images), `mirror.gcr.io` (the images of the default provisioners), GitHub (releases, raw files such as the Gateway API CRDs), `ghcr.io` (Helm charts and images, such as the NGINX Gateway Fabric's) and Open VSX (the YAML extension).
- **VS Code**: when the sandbox has `code-server` (from a kit such as the Labspace kit), the kit installs the [YAML extension](https://open-vsx.org/extension/redhat/vscode-yaml) and maps the [Score JSON schema](https://docs.score.dev/docs/score-specification/ide-linter-autocomplete/) to `score.yaml` and `*.score.yaml` files in code-server's machine settings, for validation and autocompletion in any folder. Without `code-server`, it skips both.
- **Kind in a sandbox**: the sandbox VM has no `/dev/kmsg`, without which the kubelet of a Kind node doesn't start, so a startup hook creates it. The sandbox's network proxy intercepts the TLS connections to Docker Hub with its own CA, which the Kind nodes don't trust, so the kit's `kind` wrapper adds that CA to the nodes after `kind create cluster`.

## Source

- [score-dev-mixin.yaml](score-dev-mixin.yaml): the descriptor (port, network policy, install and startup hooks)
- [score-dev-mixin.dockerfile](score-dev-mixin.dockerfile): installs the tools, the `kind` wrapper and code-server's machine settings

The Score Labspace's content kit, [../score-labsbx-mixin](../score-labsbx-mixin), requires this kit: see [docs/sbx.md](../../docs/sbx.md).
