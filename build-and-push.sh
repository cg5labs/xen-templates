#!/usr/bin/env bash
set -euo pipefail

: "${GOCD_REGISTRY_USERNAME:?GoCD registry username is required}"
: "${GOCD_REGISTRY_PASSWORD:?GoCD registry password is required}"
: "${GO_PIPELINE_LABEL:?GoCD pipeline label is required}"

if [[ ! "$GO_PIPELINE_LABEL" =~ ^[A-Za-z0-9._-]+$ ]]; then
  printf 'Invalid GoCD pipeline label for an image tag.\n' >&2
  exit 2
fi

registry="gocd.cg5labs.net"
image="${registry}/gocd-utility:${GO_PIPELINE_LABEL}"
build_context="$(pwd -P)/xen-templates/docker"
script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
docker_config="$(mktemp -d "${TMPDIR:-/tmp}/gocd-registry-auth.XXXXXX")"
nerdctl=(nerdctl --address /run/containerd.sock --hosts-dir "$script_directory/certs.d")
cleanup() {
  rm -rf -- "$docker_config"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
export DOCKER_CONFIG="$docker_config"

if [[ ! -f "$build_context/Dockerfile" ]]; then
  printf 'The xen-templates Docker build context is missing: %s\n' "$build_context" >&2
  exit 2
fi

printf '%s' "$GOCD_REGISTRY_PASSWORD" |
  "${nerdctl[@]}" login --username "$GOCD_REGISTRY_USERNAME" --password-stdin "$registry"

buildctl --addr unix:///run/buildkit/buildkitd.sock build \
  --progress plain \
  --frontend dockerfile.v0 \
  --local "context=$build_context" \
  --local "dockerfile=$build_context" \
  --opt filename=Dockerfile \
  --output "type=image,\"name=$image,${registry}/gocd-utility:latest\",push=true"
