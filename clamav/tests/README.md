# Validate ClamAV container variants

The credentialed release jobs build uniquely tagged candidates before they
update any release aliases. A candidate keeps the same image index digest
through registry validation, runtime validation and promotion. A failed check
stops promotion. The release agents need Docker with Buildx, `jq` and access
to the candidate repositories. They must be able to run Linux containers and
create volumes, bind mounts and private networks.

The registry check compares every platform and its digest, and requires an SBOM
and provenance attestation for each platform. The release job also starts each
candidate on the agent's native architecture and checks its distribution and
user identity. In the Debian development job this validates the images that
will own `unstable` and `unstable_base` on Docker Hub and public ECR. The Alpine
development job promotes only `unstable-alpine` and `unstable_base-alpine`.

The runtime suite runs on both 1.6 release pairs, both development image pairs and the maintained
Debian preview pairs. It covers final user identity, database bootstrap and
cached startup, scanning, volume ownership and migration, config overrides,
FreshClam notifications, restricted-container operation and custom-command
health. For maintained Debian releases it also checks the rootful images.
Maintain candidate tags under the release repositories' retention policy.

Run the same runtime checks manually on a Linux container host with the
candidate images pulled locally. For 1.4 and 1.5, pass the preview pair
followed by the rootful pair. For 1.6 and unstable, pass only the
unprivileged pair.

The 1.6 Jenkins jobs use the `rel/1.6` source branch by default. Stage the
release with separate Docker Hub and ECR destinations and the Debian
`IS_LATEST` flag disabled. Once the release is approved, the Debian job
publishes the moving aliases with `IS_LATEST` enabled.

```sh
clamav/tests/runtime.sh \
  clamav/clamav:1.5.5_base-debian-unprivileged clamav/clamav:1.5.5-debian-unprivileged \
  clamav/clamav:1.5.5_base-debian clamav/clamav:1.5.5-debian
```

Set `CONTAINER_ENGINE=podman` for Podman. The bind-mount test needs a host
filesystem accessible to the container engine and support for setting numeric
ownership on the test directory. Set `MIRROR_IMAGE` to select a BusyBox image
with `httpd` when using a local mirror or an offline environment.

The runtime suite checks the shell examples on startup. To run that check on
its own, use `sh clamav/tests/readme-examples.sh`.

For a manual registry check, pass one equivalent tag group at a time. Compare
preloaded images and database-free base images in separate invocations.

```sh
clamav/tests/registry.sh linux/amd64,linux/arm64,linux/ppc64le \
  clamav/clamav:1.5.5-debian-unprivileged \
  clamav/clamav:1.5-debian-unprivileged \
  public.ecr.aws/cisco/clamav/clamav:1.5.5-debian-unprivileged
```
