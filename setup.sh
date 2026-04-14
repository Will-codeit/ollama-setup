#!/usr/bin/env bash
# ollama-setup/setup.sh
# Installs ollama, downloads Gemma 4 E4B GGUF from HuggingFace, and registers
# it as a local ollama model via Modelfile.
#
# Gemma 4 model lineup: E2B | E4B | 26B-A4B (MoE) | 31B
# For GTX 1080 (8 GB VRAM), E4B Q4_K_M (4.98 GB) is the correct choice.
# The 26B-A4B MoE smallest quant is 9.88 GB — won't fit.
#
# Run once: bash setup.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── Configurable ──────────────────────────────────────────────────────────────
HF_REPO="unsloth/gemma-4-E4B-it-GGUF"
GGUF_FILE="gemma-4-E4B-it-Q4_K_M.gguf"   # 4.98 GB, fits in 8 GB VRAM
# To use a higher-quality quant instead (still fits):
#   GGUF_FILE="gemma-4-E4B-it-Q5_K_M.gguf"  # 5.48 GB
#   GGUF_FILE="gemma-4-E4B-it-Q6_K.gguf"    # 7.07 GB (tight but works)
OLLAMA_MODEL_NAME="gemma4e4b"   # name used in ollama create / ollama run
MODELS_DIR="$HOME/.local/share/ollama-gguf"
# ─────────────────────────────────────────────────────────────────────────────

HF_URL="https://huggingface.co/${HF_REPO}/resolve/main/${GGUF_FILE}"
GGUF_PATH="${MODELS_DIR}/${GGUF_FILE}"

echo "=== Installing ollama (skip if already installed) ==="
if ! command -v ollama &>/dev/null; then
    curl -fsSL https://ollama.com/install.sh | sh
else
    echo "ollama already installed: $(ollama --version)"
fi

echo ""
echo "=== Starting ollama service ==="
# Try starting the existing systemd unit (no root needed if already enabled).
# Do NOT use 'systemctl enable' — that writes system files and triggers a
# polkit auth popup.  Fall back to a plain background process if start fails.
systemctl start ollama 2>/dev/null \
    || { ollama serve &>/tmp/ollama.log & sleep 3; }

echo ""
echo "=== Downloading ${GGUF_FILE} from HuggingFace (~5 GB) ==="
mkdir -p "${MODELS_DIR}"

# Q4_K_M is ~4.98 GB; reject anything smaller than 4.9 GB as a partial download.
MIN_BYTES=4900000000
if [[ -f "${GGUF_PATH}" ]]; then
    FILE_SIZE=$(stat -c%s "${GGUF_PATH}" 2>/dev/null || echo 0)
    if (( FILE_SIZE >= MIN_BYTES )); then
        echo "Already downloaded: ${GGUF_PATH} (${FILE_SIZE} bytes)"
    else
        echo "Partial download detected (${FILE_SIZE} bytes < ${MIN_BYTES}). Re-downloading..."
        rm -f "${GGUF_PATH}"
    fi
fi

if [[ ! -f "${GGUF_PATH}" ]]; then
    if command -v wget &>/dev/null; then
        # -c resumes if the partial file is still present
        wget --progress=bar:force -c -O "${GGUF_PATH}" "${HF_URL}"
    else
        curl -L --progress-bar -C - -o "${GGUF_PATH}" "${HF_URL}"
    fi
    echo "Saved to ${GGUF_PATH}"
fi

echo ""
echo "=== Creating Modelfile ==="
MODELFILE_PATH="${SCRIPT_DIR}/Modelfile"
# Write absolute path into a temp Modelfile so ollama create works from anywhere
TMP_MODELFILE="$(mktemp)"
sed "s|FROM .*|FROM ${GGUF_PATH}|" "${MODELFILE_PATH}" > "${TMP_MODELFILE}"

echo ""
echo "=== Registering model with ollama ==="
# OLLAMA_KEEP_ALIVE=0 is set per-request in the API call, not at create time.
# The Modelfile encodes temperature / stop tokens for Gemma 4.
ollama create "${OLLAMA_MODEL_NAME}" -f "${TMP_MODELFILE}"
rm -f "${TMP_MODELFILE}"

echo ""
echo "=== Verifying ==="
ollama list | grep "${OLLAMA_MODEL_NAME}"

echo ""
echo "Done!  Quick smoke-test:"
echo "  ollama run ${OLLAMA_MODEL_NAME} 'Say hello in one sentence.'"
echo ""
echo "Configure the autoresearch loop with:"
echo "  export OLLAMA_MODEL=${OLLAMA_MODEL_NAME}"
echo "  export OLLAMA_HOST=http://localhost:11434"
echo "  python autoresearch/loop.py --backend ollama --max-experiments 50"
