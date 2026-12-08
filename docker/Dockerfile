FROM gocd/gocd-agent-alpine:v26.1.0

USER root

RUN apk add --no-cache git openssh-client python3 py3-pip

# Keep versioned binaries in your build context, after verifying their checksums.
COPY bin/packer /usr/local/bin/packer
COPY bin/tofu /usr/local/bin/tofu

# Pin Ansible and its dependencies in a requirements file.
COPY ansible-requirements.txt /tmp/ansible-requirements.txt
RUN python3 -m venv /opt/ansible \
 && /opt/ansible/bin/pip install --no-cache-dir \
       --require-hashes -r /tmp/ansible-requirements.txt

ENV PATH="/opt/ansible/bin:${PATH}"

USER go



