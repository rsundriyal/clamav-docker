#!/bin/sh
# Check one equivalent tag group after publication to staging registries.
# Requires Docker Buildx and jq.
set -eu

if [ "$#" -lt 2 ]; then
    echo "Usage: $0 PLATFORM[,PLATFORM...] TAG [ALIAS_OR_MIRROR ...]" >&2
    exit 2
fi

expected_platforms=$(printf '%s\n' "$1" | tr ',' '\n' | LC_ALL=C sort)
shift

reference_digests=
for image do
    manifest=$(docker buildx imagetools inspect --raw "$image")
    platforms=$(printf '%s\n' "$manifest" | jq -er '
        .manifests[]
        | select(.platform.os != "unknown")
        | "\(.platform.os)/\(.platform.architecture)"
    ' | LC_ALL=C sort)
    if [ "$platforms" != "$expected_platforms" ]; then
        printf 'Unexpected platforms for %s\n%s\n' "$image" "$platforms" >&2
        exit 1
    fi

    digests=$(printf '%s\n' "$manifest" | jq -er '
        .manifests[] | select(.platform.os != "unknown") | .digest
    ' | LC_ALL=C sort)
    if [ -z "$reference_digests" ]; then reference_digests=$digests; fi
    [ "$digests" = "$reference_digests" ] || {
        echo "Platform digests for $image differ from the reference tag" >&2
        exit 1
    }

    repository=${image%:*}
    for digest in $digests; do
        attestations=$(printf '%s\n' "$manifest" | jq -er --arg digest "$digest" '
            .manifests[]
            | select(.annotations."vnd.docker.reference.type" == "attestation-manifest")
            | select(.annotations."vnd.docker.reference.digest" == $digest)
            | .digest
        ')
        predicates=$(
            for attestation in $attestations; do
                docker buildx imagetools inspect --raw "$repository@$attestation" | jq -er '
                    .layers[] | .annotations."in-toto.io/predicate-type" // empty
                '
            done
        )
        printf '%s\n' "$predicates" | grep -qx 'https://spdx.dev/Document'
        printf '%s\n' "$predicates" | grep -q '^https://slsa.dev/provenance/'
    done
    echo "Verified platforms and attestations for $image"
done
