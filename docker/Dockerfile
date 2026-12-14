FROM gocd/gocd-agent-alpine:v26.1.0

ARG PACKER_VERSION=1.16.0
ARG OPENTOFU_VERSION=1.13.11

USER root

RUN apk add --no-cache bash curl git openssh-client python3 py3-pip unzip openssl mkisofs

# Download versioned binaries from their official OSS release pages and verify
# the release-provided SHA256 checksums before installing them.
RUN set -eux; \
    cd /tmp; \
    packer_archive="packer_${PACKER_VERSION}_linux_amd64.zip"; \
    tofu_archive="tofu_${OPENTOFU_VERSION}_linux_amd64.zip"; \
    curl -fsSLo "$packer_archive" \
      "https://releases.hashicorp.com/packer/${PACKER_VERSION}/${packer_archive}"; \
    curl -fsSLo packer.SHA256SUMS \
      "https://releases.hashicorp.com/packer/${PACKER_VERSION}/packer_${PACKER_VERSION}_SHA256SUMS"; \
    grep -F "  $packer_archive" packer.SHA256SUMS | sha256sum -c -; \
    unzip -q "$packer_archive" packer; \
    install -m 0755 packer /usr/local/bin/packer; \
    curl -fsSLo "$tofu_archive" \
      "https://github.com/opentofu/opentofu/releases/download/v${OPENTOFU_VERSION}/${tofu_archive}"; \
    curl -fsSLo tofu.SHA256SUMS \
      "https://github.com/opentofu/opentofu/releases/download/v${OPENTOFU_VERSION}/tofu_${OPENTOFU_VERSION}_SHA256SUMS"; \
    grep -F "  $tofu_archive" tofu.SHA256SUMS | sha256sum -c -; \
    unzip -q "$tofu_archive" tofu; \
    install -m 0755 tofu /usr/local/bin/tofu; \
    rm -f "$packer_archive" packer.SHA256SUMS packer "$tofu_archive" tofu.SHA256SUMS tofu

# Pin Ansible and its dependencies in a requirements file.
COPY ansible-requirements.txt /tmp/ansible-requirements.txt
RUN python3 -m venv /opt/ansible \
 && /opt/ansible/bin/pip install --no-cache-dir \
       --require-hashes -r /tmp/ansible-requirements.txt

ENV PATH="/opt/ansible/bin:${PATH}"

USER go



