# syntax=docker/dockerfile:1.7
#
# The Score tools, as a Docker Sandboxes kit overlay: score-compose, score-k8s,
# kind (behind a wrapper, see below), kubectl and helm land in /usr/local/bin,
# and code-server's machine settings map the Score JSON schema.
#
#   docker buildx build sbx-kits/score-dev-mixin -f sbx-kits/score-dev-mixin/score-dev-mixin.yaml
#
# Every build installs the latest release of each tool.

FROM alpine:3.22 AS build
ARG TARGETARCH
RUN apk add --no-cache curl

# Resolve the latest release tag from the GitHub redirect instead of the GitHub
# API, to avoid hitting the unauthenticated API rate limit.
RUN <<'EOF'
set -eux
latest_tag() {
  basename "$(curl -fsSLo /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest")"
}
mkdir -p /out/usr/local/bin /out/usr/local/lib/score-dev /tmp/dl
cd /tmp/dl

for tool in score-compose score-k8s; do
  version=$(latest_tag "score-spec/${tool}")
  curl -fsSL "https://github.com/score-spec/${tool}/releases/download/${version}/${tool}_${version}_linux_${TARGETARCH}.tar.gz" | tar -xz "${tool}"
  install -m 0755 "${tool}" /out/usr/local/bin/
done

version=$(latest_tag kubernetes-sigs/kind)
curl -fsSLo /out/usr/local/lib/score-dev/kind "https://kind.sigs.k8s.io/dl/${version}/kind-linux-${TARGETARCH}"

version=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
curl -fsSLo /out/usr/local/bin/kubectl "https://dl.k8s.io/release/${version}/bin/linux/${TARGETARCH}/kubectl"

version=$(latest_tag helm/helm)
curl -fsSL "https://get.helm.sh/helm-${version}-linux-${TARGETARCH}.tar.gz" | tar -xz --strip-components=1 "linux-${TARGETARCH}/helm"
install -m 0755 helm /out/usr/local/bin/

chmod 0755 /out/usr/local/bin/* /out/usr/local/lib/score-dev/*
EOF

# `kind` wrapper. The sandbox's proxy intercepts the TLS connections to Docker
# Hub with its own CA (/usr/local/share/ca-certificates/proxy-ca.crt), which
# the sandbox trusts but the Kind nodes don't: their containerd fails to pull
# images from Docker Hub (x509: certificate signed by unknown authority).
# After `kind create cluster`, add that CA to every node, restart containerd,
# and wait for the nodes to be ready.
COPY --chmod=0755 <<'EOF' /out/usr/local/bin/kind
#!/bin/sh
set -e
/usr/local/lib/score-dev/kind "$@"
[ "$1" = "create" ] && [ "$2" = "cluster" ] || exit 0
ca=/usr/local/share/ca-certificates/proxy-ca.crt
[ -f "$ca" ] || exit 0
for cluster in $(/usr/local/lib/score-dev/kind get clusters 2>/dev/null); do
  for node in $(/usr/local/lib/score-dev/kind get nodes --name "$cluster"); do
    docker cp "$ca" "$node:/usr/local/share/ca-certificates/sbx-proxy-ca.crt"
    docker exec "$node" sh -c 'update-ca-certificates >/dev/null 2>&1; systemctl restart containerd'
  done
done
kubectl wait nodes --all --for=condition=Ready --timeout=180s >/dev/null
EOF

# code-server's machine settings, read for every folder it opens: map the
# Score JSON schema to score.yaml and *.score.yaml files, for the YAML
# extension the install hook adds. Machine settings, not user settings, so they
# don't replace the user settings another kit ships (the Labspace kit does).
# Owned by the sandbox's agent user, like the rest of its home.
COPY <<'EOF' /out/home/agent/.local/share/code-server/Machine/settings.json
{
  "yaml.schemas": {
    "https://raw.githubusercontent.com/score-spec/spec/main/score-v1b1.json": ["score.yaml", "*.score.yaml"]
  },
  "redhat.telemetry.enabled": false
}
EOF
RUN chown -R 1000:1000 /out/home/agent

FROM scratch
COPY --from=build /out /
