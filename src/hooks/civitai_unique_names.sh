#!/usr/bin/env bash
# Sourced helper that re-downloads CIVITAI_LORAS with unique filenames based on model title.
# Idempotent: skips files that already exist.

civitai_unique_loras() {
    local token="${civitai_token:-${CIVITAI_TOKEN:-}}"
    local ids="${CIVITAI_LORAS:-}"
    local python="${CIVITAI_PYTHON:-python3}"
    local downloader="${RUNTIME_DIR:-}/vendor/civitai_downloader/download_with_aria.py"

    # Match the runtime's path logic. When no network volume, PERSIST_ROOT is /
    # and models live at /ComfyUI/models/...
    local dest
    if [ -d /workspace/ComfyUI ]; then
        dest="/workspace/ComfyUI/models/loras"
    else
        dest="/ComfyUI/models/loras"
    fi

    [ -n "$token" ] || { echo "[unique-loras] no civitai token; skipping"; return 0; }
    [ -n "$ids" ] && [ "$ids" != "replace_with_ids" ] || { echo "[unique-loras] no CIVITAI_LORAS; skipping"; return 0; }
    [ -f "$downloader" ] || { echo "[unique-loras] downloader missing; skipping"; return 0; }

    mkdir -p "$dest"

    IFS=',' read -r -a id_array <<< "$ids"
    for raw in "${id_array[@]}"; do
        local id
        id=$(echo "$raw" | tr -d '[:space:]')
        [ -n "$id" ] || continue

        local info
        info=$("$python" - <<'PY' "$id" "$token"
import json, sys, urllib.request, re
vid = sys.argv[1]
token = sys.argv[2]
url = f"https://civitai.com/api/v1/model-versions/{vid}"
req = urllib.request.Request(url, headers={"Authorization": f"Bearer {token}", "User-Agent": "comfyui-minimax/1.0"})
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        data = json.load(r)
    # Prefer the parent model name, fall back to version name
    name = (data.get("model") or {}).get("name") or data.get("name") or f"lora_{vid}"
    name = re.sub(r"[^A-Za-z0-9._-]+", "_", name).strip("_")
    if not name.lower().endswith((".safetensors", ".pt", ".ckpt")):
        name += ".safetensors"
    print(name)
except Exception as e:
    print(f"lora_{vid}.safetensors", file=sys.stderr)
    print(f"lora_{vid}.safetensors")
PY
) || info="lora_${id}.safetensors"

        local filename
        filename=$(echo "$info" | tail -1)
        if [ -f "$dest/$filename" ]; then
            echo "[unique-loras] already exists: $filename"
            continue
        fi

        echo "[unique-loras] downloading version $id as $filename"
        "$python" "$downloader" \
            --identifier "$id" \
            --output "$dest" \
            --filename "$filename" \
            || echo "[unique-loras] failed for $id"
    done
}
