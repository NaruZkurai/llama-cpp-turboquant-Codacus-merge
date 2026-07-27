#!/usr/bin/env bash
# Build and install compiled binaries to /nzk/bin/ with timestamp + latest symlink
set -euo pipefail

BUILD_DIR="/nzk/git/llama-cpp-turboquant-Codacus-merge/build"
INSTALL_DIR="/nzk/bin"
TIMESTAMP=$(date +%Y-%m-%d-%H-%M-%S)
VERSION_DIR="llama-turbo-${TIMESTAMP}"

echo "==> Building..."
cmake -S "$BUILD_DIR/.." -B "$BUILD_DIR" \
    -DLLAMA_GIGATOKEN=ON \
    -DGIGATOKEN_DIR=/nzk/git/gigatoken \
    -DLLAMA_BUILD_TOOLS=ON \
    -DLLAMA_BUILD_SERVER=ON \
    -DLLAMA_BUILD_UI=OFF \
    -DLLAMA_BUILD_EXAMPLES=OFF \
    -DLLAMA_BUILD_TESTS=OFF \
    -DLLAMA_BUILD_APP=OFF \
    -DBUILD_SHARED_LIBS=OFF \
    2>&1 | tail -3

make -j$(nproc) -C "$BUILD_DIR" llama-server llama-cli 2>&1 | tail -3

echo "==> Installing to ${INSTALL_DIR}/${VERSION_DIR}"
mkdir -p "${INSTALL_DIR}/${VERSION_DIR}"
cp "$BUILD_DIR/bin/llama-server" "${INSTALL_DIR}/${VERSION_DIR}/llama-server"
cp "$BUILD_DIR/bin/llama-cli"    "${INSTALL_DIR}/${VERSION_DIR}/llama-cli"
strip "${INSTALL_DIR}/${VERSION_DIR}/llama-server"
strip "${INSTALL_DIR}/${VERSION_DIR}/llama-cli"

echo "==> Updating latest symlink"
ln -sfn "${INSTALL_DIR}/${VERSION_DIR}" "${INSTALL_DIR}/llama-turbo-latest"

echo "==> Updating VS Code chat model config..."
CHAT_CONFIG="$HOME/.config/Code/User/chatLanguageModels.json"
if [ -f "$CHAT_CONFIG" ]; then
    # Build a temporary config with the "Local pc model" entry updated
    # using the build timestamp as version marker
    BUILD_DATE=$(date +%Y-%m-%d)
    # Use python3 to safely update the JSON (avoids sed regex hell on JSON)
    python3 -c "
import json, sys
with open('$CHAT_CONFIG') as f:
    config = json.load(f)
for entry in config:
    if entry.get('name') == 'Local pc model':
        for model in entry.get('models', []):
            model['name'] = f\"bonsai 27b Turbo (Local) [{model.get('id', '?').replace('.gguf', '')}]\"
            model['url'] = 'http://localhost:61337/v1/chat/completions'
            model['toolCalling'] = True
            model['maxInputTokens'] = 240000
            model['maxOutputTokens'] = 16000
        break
with open('$CHAT_CONFIG', 'w') as f:
    json.dump(config, f, indent=2)
    f.write('\n')
print('Updated Local pc model config')
" 2>&1 | tail -3
fi

echo "==> Done:"
ls -lh "${INSTALL_DIR}/${VERSION_DIR}/"
ls -lh "${INSTALL_DIR}/llama-turbo-latest"
