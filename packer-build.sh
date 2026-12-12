#!/usr/bin/env bash
set -euo pipefail

script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
packer_directory="$script_directory/packer"
template="ubuntu/ubuntu-2604.pkr.hcl"

if ! command -v python3 >/dev/null 2>&1; then
  printf 'python3 is required to render the cloud-init configuration.\n' >&2
  exit 127
fi

if ! command -v packer >/dev/null 2>&1; then
  printf 'packer is required to build the HCL template.\n' >&2
  exit 127
fi

cd -- "$packer_directory"

python3 bin/build.py --dist ubuntu-2604
packer init "$template"
packer build "$template"
