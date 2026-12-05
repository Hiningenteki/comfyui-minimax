#!/usr/bin/env bash
# Sourced helper that re-downloads CIVITAI_LORAS with unique filenames based on model title.
# Run after the normal civitai_downloads if you want unique names.
# Idempotent: skips files that already exist.

civitai_unique_loras() {
    local token="${civitai_token:-${CIVITAI_TOKEN:-}}"
    local ids="${CIVITAI_LORAS:-}"
    local dest="${PERSIST_ROOT:-/}/ComfyUI/models/loras"
    local python="${CIVITAI_PYTHON:-python3}"
    local downloader="${RUNTIME_DIR:-}/vendor/civitai_downloader/download_with_aria.py"

    [ -n "$token" ] || { echo "[unique-loras] no civitai token; skipping"; return 0; }
    [ -n "$ids" ] && [ "$ids" != "replace_with_ids" ] || { echo "[unique-loras] no CIVITAI_LORAS; skipping"; return 0; }
    [ -f "$downloader" ] || { echo "[unique-loras] downloader missing; skipping"; return 0; }

    mkdir -p "$dest"

    IFS=',' read -r -a id_array <<< "$ids"
    for raw in "${id_array[@]}"; do
        local id
        id=$(echo "$raw" | tr -d '[:space:]')
        [ -n "$id" ] || continue

        # Fetch model version info
        local info
        info=$("$python" -c '
import json, sys, urllib.request
vid = sys.argv[1]
url = f"https://civitai.com/api/v1/model-versions/{vid}"
req = urllib.request.Request(url, headers={"Authorization": f"Bearer {sys.argv[2]}"})
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        data = json.load(r)
    name = data.get("name") or data.get("model", {}).get("name") or f"lora_{vid}"
    # sanitize
    import re
    name = re.sub(r"[^A-Za-z0-9._-]+", "_", name).strip("_")
    if not name.lower().endswith((".safetensors", ".pt", ".ckpt")):
        name += ".safetensors"
    print(name)
except Exception as e:
    print(f"lora_{vid}.safetensors")
' "$id" "$token" 2>/dev/null) || info="lora_${id}.safetensors"

        local filename="$info"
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
