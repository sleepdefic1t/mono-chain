#!/usr/bin/env bash

echo "Formatting protobuf files"
find ./proto -name "*.proto" -exec clang-format -i {} \;

set -e

echo "Generating gogo proto code"
GIT_ROOT=$(git rev-parse --show-toplevel)
TMP_DIR=$(mktemp -d)

buf generate --template="${GIT_ROOT}/proto/buf.gen.gogo.yaml" --output="${TMP_DIR}"
cp -rf "${TMP_DIR}/github.com/monolythium/mono-chain/" "${GIT_ROOT}"
rm -rf "${TMP_DIR}"

go mod tidy

echo "Proto generation complete"
