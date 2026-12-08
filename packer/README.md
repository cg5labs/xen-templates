## Examples

In order for new users to get up and running with the packer builder, a few examples of building a machine image with popular distros have been created.

In order to see an exhaustive list of configuration options for the packer builder please see the [following documentation](../docs/builders/xenserver-iso.html.markdown). This doc will focus on the details relevant to the particular distro.

### Running the examples

Install the Ubuntu 24.04 build script dependency:

```sh
python3 -m pip install -r requirements.txt
```

### Find the XenServer storage repository names

`remote_host` and `remote_username` are the SSH host and account on the primary hypervisor (pool master), not credentials for the VM being built. Use that connection to list the pool's storage repositories:

```sh
ssh "$PKR_VAR_remote_username@$PKR_VAR_remote_host" \
  'xe sr-list params=uuid,name-label,type'
```

Use the `name-label` of a writable VM storage repository for `PKR_VAR_sr_name`. For the ISO repository, list repositories of type `iso` and use its `name-label` for `PKR_VAR_sr_iso_name`:

```sh
ssh "$PKR_VAR_remote_username@$PKR_VAR_remote_host" \
  'xe sr-list type=iso params=uuid,name-label'
```

If you have an SR UUID and need its label specifically:

```sh
ssh "$PKR_VAR_remote_username@$PKR_VAR_remote_host" \
  'xe sr-param-get uuid=<SR_UUID> param-name=name-label'
```

Set all required Packer variables. `PKR_VAR_remote_host` must be the resource pool primary (the master):

```sh
export PKR_VAR_remote_host='xenserver.example.net'
export PKR_VAR_remote_username='xen-user'
export PKR_VAR_sr_name='storage-repository'
export PKR_VAR_sr_iso_name='iso-repository'
export PKR_VAR_ssh_username='testuser'
read -r -s -p 'XenServer password: ' PKR_VAR_remote_password; printf '\n'; export PKR_VAR_remote_password
read -r -s -p 'SSH password: ' PKR_VAR_ssh_password; printf '\n'; export PKR_VAR_ssh_password
```

From this directory, pass the distribution name to render its autoinstall config, then run the matching Packer config. The distribution must have both `ubuntu/<dist>.pkr.hcl` and `http/<dist>/user-data.j2`:

```sh
python3 bin/build.py --dist ubuntu-2404
packer init ubuntu/ubuntu-2404.pkr.hcl
packer build ubuntu/ubuntu-2404.pkr.hcl
```

For another configured distribution, such as `ubuntu-2604`, pass that name to `--dist` and use the matching HCL path with `packer init` and `packer build`.

The script hashes `PKR_VAR_ssh_password` with SHA-512 crypt, renders `http/<dist>/user-data.j2` to `http/<dist>/user-data`, and exits without starting Packer. The generated user-data file is created with owner-only permissions and is ignored by Git. The same password is used by Packer to connect over SSH and run the cloud-init wait command.

Both Ubuntu autoinstall templates explicitly install `cloud-init`; its systemd generator starts the appropriate units on boot. After the build VM's initial cloud-init run, Packer clears its cached state and seed and empties `/etc/machine-id`, so each Xen clone processes its own cloud-config and generates a unique machine ID (and DHCP client identifier) on startup.

### Ubuntu

The Ubuntu example uses the [autoinstall tool](https://ubuntu.com/server/docs/install/autoinstall) to configure the VM template. Please see the [autoinstall docs](https://ubuntu.com/server/docs/install/autoinstall-reference) for an exhaustive list of what is supported.

Packer will create a http server to serve the files as specified from the `http_directory` specified in the builder configuration. This is where the [user-data](http/ubuntu-2004/user-data) and [meta-data](http/ubuntu-2004/meta-data) for autoinstall must be present.

### Centos

The Centos examples use kickstart files to configure the VM template. Please see the [kickstart documentation](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/7/html/installation_guide/sect-kickstart-syntax) for the options that are supported.

Packer will create a http server to serve the files as specified from the `http_directory` specified in the builder configuration. This is where the [kickstart config](http/centos8/ks-centos8.cfg) file must be present.
