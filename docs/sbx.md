# Run the lab in a Docker Sandbox

You can run this lab with [`sbx`](https://docs.docker.com/ai/sandboxes/) instead of Docker Compose. Everything (instructions, VS Code, and a private Docker engine for the lab, the Kind cluster included) runs in a single microVM, and `sbx rm` removes everything the lab created.

> [!NOTE]
> No AI agent is involved, even though this runs in Docker Sandboxes: the lab uses the plain `shell` sandbox, and you type every command yourself.

## The kits

This option uses [Sandbox Kits](https://github.com/docker/sandbox-kit-spec), layered onto the `shell` sandbox:

- the **Labspace kit** from [mathieu-benoit/labsbxes](https://github.com/mathieu-benoit/labsbxes), which runs the interface and the IDE;
- the **score-dev-mixin kit** of this repository (in [sbx-kits/score-dev-mixin/](../sbx-kits/score-dev-mixin)), which carries the lab's tools (`score-compose`, `score-k8s`, `kind`, `kubectl` and `helm`), the port of the app deployed with `score-compose` (`8080`), the network access they need, and the VS Code YAML extension with the Score JSON schema mapping, set up in the Labspace kit's `code-server`. It doesn't depend on the lab: add it to any sandbox to use Score there (see its [README](../sbx-kits/score-dev-mixin/README.md));
- the **content kit** of this repository (in [sbx-kits/score-labsbx-mixin/](../sbx-kits/score-labsbx-mixin)), which carries `labspace/` (with the lab's icon, `labspace/icon.svg`, as the browser tab icon and the logo of the instructions header, and its colors, `labspace/theme.css`) and the sample app. It requires the Labspace kit and the score-dev-mixin kit: `sbx` refuses to start it without them.

They are also published together as one reference: the **kit set** [score-labsbx.yaml](../score-labsbx.yaml) merges the three with the `shell` sandbox into a single workload kit, `docker.io/scorespec/score-labsbx` (see [Kit sets](https://docs.docker.com/ai/sandboxes/customize/author/kit-sets/)).

## Before you start

The kits of this lab are on Docker Hub, but the Labspace kit is on GHCR, and by default `sbx` only installs kits from `docker.io/` and `dhi.io/`, so first allow the Labspace kit's namespace:

```bash
sbx settings set kit.allowedSources '["docker.io/","dhi.io/","ghcr.io/mathieu-benoit/"]'
```

## Run the lab

From an empty folder (`sbx run` mounts the current folder as the workspace), run the kit set:

```bash
sbx run docker.io/scorespec/score-labsbx:latest -p 3030:3030 -p 8085:8085 -p 8080:8080 --name score-lab -d
```

This is the same as passing the three kits yourself onto `shell`:

```bash
sbx run shell --kit ghcr.io/mathieu-benoit/labsbxes/labspace:latest --kit docker.io/scorespec/score-dev-mixin:latest --kit docker.io/scorespec/score-labsbx-mixin:latest -p 3030:3030 -p 8085:8085 -p 8080:8080 --name score-lab -d
```

The set pins the exact version of each kit it was built with, including `shell`, so it changes only when it is republished; passing the three `:latest` kits onto `shell` picks up each one's newest version.

Then open the Labspace in your web browser: <http://localhost:3030>.

- `-p 3030:3030` pins the Labspace's address: without it, `sbx` picks a random host port, that `sbx port ls score-lab` lists for the sandbox port `3030`.
- `-p 8085:8085` is required: the Labspace embeds the IDE at `http://localhost:8085`.
- `-p 8080:8080` lets you open the workload deployed with `score-compose` (`http://<dns>.localhost:8080`) from your own web browser.
- Stop the lab with `sbx stop score-lab`, restart it with `sbx run --name score-lab -d`.

## Contribute to the lab

From a clone of this repository, you can run the local versions of the score-dev-mixin and content kits instead of the published ones:

```bash
sbx run shell --kit ghcr.io/mathieu-benoit/labsbxes/labspace:latest --kit ./sbx-kits/score-dev-mixin --kit ./sbx-kits/score-labsbx-mixin -p 3030:3030 -p 8085:8085 -p 8080:8080 --name score-lab -d
```

`sbx` builds `./sbx-kits/score-labsbx-mixin` on its own, so that local kit carries the sample app but not the lab's instructions: the Labspace kit serves the clone's own `labspace/`, and the IDE opens the clone's `project/` folder, into which the kit copies the sample app at the first start (it is ignored by Git, see [.gitignore](../.gitignore)). Run it from the clone, not from an empty folder. Add `--kit-arg devMode=true` to see markdown edits live.

## Tear down the lab

When you are done, delete the sandbox:

```bash
sbx rm score-lab
```

This removes everything the lab created: the containers, images, volumes, networks and Kind cluster of the sandbox's private Docker engine, and your changes to the lab's project. When you ran from a clone with `./sbx-kits/score-labsbx-mixin`, the sample app and your edits to it are in the clone's `project/` folder and stay there.

## How it works

A few things differ from the Compose setup, and the kits take care of them:

- The sandbox VM has no `/dev/kmsg`, without which the kubelet of the Kind node doesn't start: a startup hook of the score-dev-mixin kit creates it.
- The sandbox's network proxy intercepts the TLS connections to Docker Hub with its own CA, which the Kind nodes don't trust: the score-dev-mixin kit's `kind` wrapper adds that CA to the nodes after `kind create cluster`.
- The sandbox only reaches the hosts its network policy allows: the score-dev-mixin kit allows the ones the tools use (Docker Hub, `mirror.gcr.io`, GitHub, `ghcr.io`), and the content kit adds `dhi.io`, for the sample app's Dockerfile.

## How the kits are published

The three kits are published by [.github/workflows/publish-kit.yaml](../.github/workflows/publish-kit.yaml) on every push to `main`: first the score-dev-mixin kit, `docker.io/scorespec/score-dev-mixin`, and the content kit, `docker.io/scorespec/score-labsbx-mixin`, then the kit set, `docker.io/scorespec/score-labsbx`, so the set always includes the kits just published (and the newest `shell` and Labspace kits).

- For each, only `:latest` is published, and it follows `main`.
- The content kit is built from the repository root (`docker buildx build . -f sbx-kits/score-labsbx-mixin/score-labsbx-mixin.yaml`), which is how the published kit carries `labspace/`.
- Pull requests only build and validate the score-dev-mixin and content kits, with [kit-tck](https://github.com/docker/sandbox-kit-spec).
- The score-dev-mixin kit always installs the latest `score-compose`, `score-k8s`, `kind`, `kubectl` and `helm` releases, at the time it is built.
- They are pushed to the `scorespec` Docker Hub organization like the Compose Labspace ([publish-labspace.yaml](../.github/workflows/publish-labspace.yaml)), with the same OIDC login.
