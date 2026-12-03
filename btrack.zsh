#!/usr/bin/env zsh

# stop at the first failure, on unset variables, and on failed pipes
setopt err_exit no_unset pipe_fail

vocalsep() {
    # 1: path of file to separate; 2: tracks root folder
    audio-separator "${1}" \
      --model_filename model_bs_roformer_ep_317_sdr_12.9755.ckpt \
      --model_file_dir "/tmp/audio-separator-models/" \
      --output_dir "${2}/stems" \
      --output_format flac \
      --normalization 1.0 \
      --mdxc_batch_size 4 \
      --mdxc_overlap 2 \
      --custom_output_names '{"Vocals": "vocals", "Instrumental": "no_vocals"}'
}

basssep() {
    # 1: path of file to separate; 2: tracks root folder
    local track_name="${1:t:r}"
    local outdir="${2}/stems"

    mkdir -p "${outdir}"

    demucs --flac --int24 -d mps -n htdemucs_ft --two-stems=bass --shifts=2 -o "${outdir}" "${1}"

    mv -f "${outdir}/htdemucs_ft/${track_name}/bass.flac" "${outdir}/bass.flac"
    mv -f "${outdir}/htdemucs_ft/${track_name}/no_bass.flac" "${outdir}/no_bass.flac"
    rmdir "${outdir}/htdemucs_ft/${track_name}" "${outdir}/htdemucs_ft" 2>/dev/null || true
}

pianosep() {
    # 1: path of file to separate; 2: tracks root folder
    local outdir="${2}/stems"
    local raw="$(mktemp -d)"

    mkdir -p "${outdir}"

    audio-separator "${1}" \
      --model_filename BS-Roformer-SW.ckpt \
      --model_file_dir "/tmp/audio-separator-models/" \
      --output_dir "${raw}" \
      --output_format flac \
      --normalization 1.0 \
      --mdxc_batch_size 4 \
      --mdxc_overlap 2 \
      --custom_output_names '{"Piano": "piano", "Bass": "_bass", "Drums": "_drums", "Other": "_other", "Vocals": "_vocals", "Guitar": "_guitar"}'

    mv -f "${raw}/piano.flac" "${outdir}/piano.flac"
    rm -rf "${raw}"

    # backing track = input - piano
    ffmpeg -v error -y -i "${1}" -i "${outdir}/piano.flac" -filter_complex \
      "[0:a]aresample=44100,aformat=sample_fmts=fltp[mix];
       [1:a]aformat=sample_fmts=fltp,aeval='-val(ch)':c=same[neg];
       [mix][neg]amix=inputs=2:duration=first:normalize=0" \
      -sample_fmt s32 "${outdir}/no_piano.flac"
}

main() {
    if (( $# != 2 )); then
        echo "usage: btrack [title] [URL]"
        return 1
    fi

    local root="${HOME}/Music2/Backing Tracks/${1}"
    mkdir -p "${root}"

    local format="flac"

    local fname="${1}.${format}"
    local fpath="${root}/${fname}"

    if [[ -f "${fpath}" ]]; then
        echo "${fname} already exists. Skipping yt-dlp download."
    else
        yt-dlp -x --audio-format ${format} --audio-quality 0 -P "${root}" -o "${1}.%(ext)s" "${2}"
    fi

    local flacs=("$root"/*.flac(N.))
    local count=$#flacs
    #
    # Only the backing tracks are kept here. Work in a scratch folder so these
    # runs don't overwrite or leave extra files in "${root}/stems".
    local work="$(mktemp -d)"
    local nobass="${1} (No Bass).${format}"
    local nokeys="${1} (No Keyboards).${format}"
    local inst="${1} (Instrumental).${format}"
    local novoc_nokeys="${1} (No Vocals + Keyboards).${format}"
    local novoc_nobass="${1} (No Vocals + Bass).${format}"
    local nobass_nokeys="${1} (No Bass + Keyboards).${format}"
    local novoc_nobass_nokeys="${1} (No Vocals + Bass + Keyboards).${format}"

    case "$count" in
        0)
            echo "Error: no source flac found" >&2
            rm -rf "${work}"
            return 1
            ;;
        # individual backing tracks
        1)
            echo "Processing bass backing track"
            basssep "${fpath}" "${root}"
            mv "${root}/stems/no_bass.${format}" "${root}/${nobass}"
            mv "${root}/stems/bass.${format}" "${root}/stems/${1} (Bass Only).${format}"
            ;&
        2)
            echo "Processing keys backing track"
            pianosep "${fpath}" "${root}"
            mv "${root}/stems/no_piano.${format}" "${root}/${nokeys}"
            mv "${root}/stems/piano.${format}" "${root}/stems/${1} (Keyboards Only).${format}"
            ;&
        3)
            echo "Processing instrumental"
            vocalsep "${fpath}" "${root}"
            mv "${root}/stems/no_vocals.${format}" "${root}/${inst}"
            mv "${root}/stems/vocals.${format}" "${root}/stems/${1} (Vocals Only).${format}"
            ;&
    # --- Remaining 4 combinations (chained Piano -> Bass) ---
        4)
            # 4. No Vocals + Keyboards (run pianosep on Instrumental)
            echo "Processing vocals + keys bt"
            pianosep "${root}/${inst}" "${work}"
            mv "${work}/stems/no_piano.${format}" "${root}/${novoc_nokeys}"
            ;&
        5)
            # 5. No Vocals + Bass (run basssep on Instrumental)
            echo "Processing vocals + bass bt"
            basssep "${root}/${inst}" "${work}"
            mv "${work}/stems/no_bass.${format}" "${root}/${novoc_nobass}"
            ;&
        6)
            # 6. No Bass + Keyboards (run basssep on No Keyboards — keeps Piano -> Bass order)
            echo "Processing bass + keys bt"
            basssep "${root}/${nokeys}" "${work}"
            mv "${work}/stems/no_bass.${format}" "${root}/${nobass_nokeys}"
            ;&
            # 7. No Vocals + Bass + Keyboards (run basssep on No Vocals + Keyboards 
            #   — keeps Vocals -> Piano -> Bass order)
        7)
            echo "Processing bass + keys + vocals bt"
            basssep "${root}/${novoc_nokeys}" "${work}"
            mv "${work}/stems/no_bass.${format}" "${root}/${novoc_nobass_nokeys}"
            ;;
        *)
            echo "Nothing to process."
            ;;
    esac

    rm -rf "${work}"
}

main "$@"

