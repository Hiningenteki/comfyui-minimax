#!/usr/bin/env bash
# RefMod Studio folder loaders resolve these names under ComfyUI's input/.
# Select the available deployment root even without runtime environment vars.
# mkdir -p preserves uploaded references on repeated boots.
if test -d /workspace; then
    mkdir -p /workspace/ComfyUI/input/refmod_images \
             /workspace/ComfyUI/input/refmod_video
else
    mkdir -p /ComfyUI/input/refmod_images \
             /ComfyUI/input/refmod_video
fi

# BlockFlow Studio reads its workflow labels from ComfyUI's user/default/blockflow.
# Replace only the minimax folder there with this template's .blockflow files.
# Do nothing when a path is empty or there are no label files.
bfl_src="${TEMPLATE_DIR:-}"
bfl_root="${PERSIST_ROOT:-}"
if [ -n "$bfl_src" ] && [ -n "$bfl_root" ] && compgen -G "$bfl_src/.blockflow/*.json" > /dev/null; then
    bfl_dest="$bfl_root/user/default/blockflow/minimax"
    rm -rf "$bfl_dest" && mkdir -p "$bfl_dest" && cp "$bfl_src"/.blockflow/*.json "$bfl_dest"/ \
        || echo "[pre_launch] warning: could not copy the BlockFlow labels"
fi
unset bfl_src bfl_root bfl_dest

# Re-download CIVITAI_LORAS with unique filenames based on model title
if [ -f "${TEMPLATE_DIR:-}/src/hooks/civitai_unique_names.sh" ]; then
    # shellcheck disable=SC1091
    source "${TEMPLATE_DIR}/src/hooks/civitai_unique_names.sh"
    civitai_unique_loras || echo "[pre_launch] unique LoRA download step finished with warnings"
fi
