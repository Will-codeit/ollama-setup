# ollama-setup

Local Ollama + Gemma 4 E4B setup for [nn-lab](../nn-lab) autoresearch.

## Quick start

```bash
bash setup.sh
```

Downloads `gemma-4-E4B-it-Q4_K_M.gguf` (~5 GB) from HuggingFace, then
registers it as the `gemma4e4b` model in ollama via a local Modelfile.

## Gemma 4 model lineup vs GTX 1080 (8 GB VRAM)

| Model | Architecture | VRAM (Q4_K_M) | Fits? |
|---|---|---|---|
| gemma-4-E4B | Dense, 4.5B effective | **4.98 GB** | Yes, comfortable |
| gemma-4-26B-A4B | MoE, 3.8B active | 13.4 GB min | No — even 2-bit is 9.88 GB |
| gemma-4-31B | Dense | >> 8 GB | No |

`gemma-4-E4B` Q4_K_M at 4.98 GB leaves 3+ GB free while training runs.
Set `OLLAMA_KEEP_ALIVE=0` in API calls to unload immediately after inference,
returning the full 8 GB to the training process.

## What "E4B" means

The "E" stands for *effective* parameters. E4B has 4.5 B effective weights
(8 B total including Per-Layer Embeddings used only for lookups). It behaves
like a 4–5 B model for inference speed and VRAM, while punching above its
weight on benchmarks.

## Autoresearch integration

```bash
# In nn-lab directory:
export OLLAMA_MODEL=gemma4e4b
export OLLAMA_HOST=http://localhost:11434
python autoresearch/loop.py --backend ollama --max-experiments 50

# Monitor:
tail -f autoresearch/loop.log
cat autoresearch/results.tsv
```

Pass `keep_alive=0` in each `/api/generate` or `/api/chat` request body
(or set `OLLAMA_KEEP_ALIVE=0` before calling) so the model unloads from
VRAM immediately after each inference call.

## Useful ollama commands

```bash
ollama list                     # show installed models
ollama run gemma4e4b            # interactive chat (test it)
ollama ps                       # show loaded models + VRAM usage
ollama rm gemma4e4b             # remove the model registration
```

The GGUF file itself lives at `~/.local/share/ollama-gguf/` and is not
removed by `ollama rm` — delete it manually if you need the disk space.

## Service management

```bash
systemctl status ollama         # check service
systemctl restart ollama        # restart
journalctl -u ollama -f         # logs
```

## Files

| File | Purpose |
|---|---|
| `setup.sh` | Download GGUF + register with ollama |
| `Modelfile` | Chat template and sampling params for Gemma 4 |

