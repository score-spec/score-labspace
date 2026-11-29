# syntax=docker/dockerfile:1.7
#
# Content overlay of the Score Labspace on Docker Sandboxes. Same result as the
# workspace setup script in compose.override.yaml, done at build time: the
# lab's instructions and the sample app land where the Labspace kit looks for
# them (/opt/labspace/content/{labspace,project}). The tools the lab uses come
# from the score-dev kit (../score-dev).
#
# The build context is the repository root (CI, see docs/sbx.md):
#   docker buildx build . -f sbx-kits/score-labsbx-mixin/score-labsbx-mixin.yaml
#
# The `[e]` wildcard makes the COPY of labspace/ a no-op when the folder isn't
# in the context, which is the case when sbx builds this folder on its own
# (`--kit ./sbx-kits/score-labsbx-mixin` from a clone): the Labspace kit then
# serves the clone's own labspace/, and seed-project.sh copies the sample app
# into its project/.

FROM alpine:3.22 AS build
RUN apk add --no-cache git

# Startup hook, after the Labspace kit staged the lab: when the folder the IDE
# opens has no score.yaml (the clone's project/ folder, when run from a clone),
# copy the sample app into it, without overwriting what is there.
COPY --chmod=0755 <<'EOF' /out/opt/score-labspace/seed-project.sh
#!/bin/sh
set -eu
project="$(cat /labspace/project-dir)"
[ -f "$project/score.yaml" ] || cp -rn /opt/labspace/content/project/. "$project/"
EOF

# The sample app is the project the learner works on. Its .vscode/settings.json
# maps the Score JSON schema like the score-dev kit's code-server machine
# settings do; the lab keeps the file because its instructions link to it
# (labspace/02-score-spec.md).
RUN <<'EOF'
set -eux
project=/out/opt/labspace/content/project
git clone https://github.com/score-spec/sample-score-app "$project"
mkdir -p "$project/.vscode"
cat > "$project/.vscode/settings.json" <<JSON
{
  "yaml.schemas": {
    "https://raw.githubusercontent.com/score-spec/spec/main/score-v1b1.json": ["score.yaml", "*.score.yaml"]
  },
  "redhat.telemetry.enabled": false
}
JSON
echo ".vscode/" >> "$project/.git/info/exclude"
chown -R 1000:1000 "$project"
EOF

FROM scratch
COPY --from=build /out /
COPY labspac[e] /opt/labspace/content/labspace
