# btrack - automated stem separation for backing track creation

## Summary

btrack is a macOS zsh script that downloads an audio file using [yt-dlp](https://github.com/yt-dlp/yt-dlp) and performs stem separation using [audio-separator](https://github.com/nomadkaraoke/python-audio-separator) as well as [demucs](https://pypi.org/project/demucs/) to save backing tracks and instrument stems for vocals, bass, keyboards, and combinations of these three instruments.

## Status

This zsh version works but is no longer being extended. It is preserved as
[`v0.1.0-zsh`](https://github.com/fescallon/btrack/releases/tag/v0.1.0-zsh).
Development continues in a Python rewrite (see [Planned](#planned)).

## Usage

```zsh
btrack title url
```

### Arguments

`title`: Title for the downloaded file

`url`: File URL

## Output

The script outputs all files to `${HOME}/Music2/Backing Tracks/title` (referred to as `ROOT` from now on). 

The following operations are performed:

1. Source audio is downloaded from `url`, stored as `ROOT/title.flac`
2. The following stems are separated
    - vocals
    - keyboards
    - bass

    For each of these stems, the backing track is saved as `ROOT/title (No <Instrument>).flac`. For the vocal backing track, the file is named `title (Instrumental).flac`.

    The stems for each of these instruments is saved in `ROOT/stems/`, each titled `title (<Instrument> Only).flac`

3. Backing tracks for all combinations of these instruments are generated and  saved at `ROOT`. No further isolated instruments are saved in `ROOT/stems/`. 

    The backing tracks are stored as `title (No <Instrument 1> + <Instrument 2>)`, and `title (No Vocals + Bass + Keyboards)` for the track with all three instruments removed.

If the script is interrupted (e.g. through `Ctrl-C`), it can be resumed by running it again with the same arguments. `yt-dlp` will skip re-downloading the source file if it is present in `ROOT`, and the script will process only the remaining backing tracks. 

The backing tracks are created in the following sequence:

1. Bass
2. Keyboards
3. Vocals
4. Vocals + Keyboards
5. Vocals + Bass
6. Bass + Keyboards
7. Vocals + Bass + Keyboards

## Models used

For vocals, `audio-separator` with model `model_bs_roformer_ep_317_sdr_12.9755.ckpt` is used.

For bass, fine-tuned Demucs v4 (`htdemucs_ft`) is used through the `demucs` Python package.

For keyboards, `audio-separator` with model `BS-Roformer-SW.ckpt` is used.

### Notes on keyboard separation

The keyboard backing tracks usually only lack piano (both acoustic and electric), while other keyboards like synths and organs are still in the mix.

Additionally, since stem separators usually focus on vocals, bass, and drums, I wasn't able to find a specialized model that could output only the keyboard stem and the mix with no keyboards. `audio-separator` instead outputs stems for multiple instruments, and the script uses `ffmpeg` to subtract the keyboard stem from the original `title.flac` file. This is not ideal since it causes the backing track to have some bleed (keyboards can still be heard faintly in the background), but until now it has been completely unnoticeable for me when playing along to the tracks.

## Prerequisites

- zsh
- [yt-dlp](https://github.com/yt-dlp/yt-dlp)
- [demucs](https://pypi.org/project/demucs/)
- [audio-separator](https://pypi.org/project/audio-separator/)
- [ffmpeg](https://ffmpeg.org/)

## Limitations

- The output directory is currently fixed to `~/Music2/Backing Tracks`
- Stems are fixed to vocals, bass and keyboards, and their combinations
- Resuming only counts existing outputs; a partial or deleted file can break it
- Interrupting with Ctrl-C does not clean up intermediate files. Leftovers from the interrupted step stay in the temporary work folder
- Apple Silicon only (uses GPU acceleration via MPS)

## Planned

- Rewrite in Python, installable as a package (`pip install`)
- Configurable output directory (`BTRACK_OUT`)
- Local file input as an alternative to a URL
- Selectable stems
- Robust resume and Ctrl-C cleanup
- CPU and CUDA support in addition to MPS

## Disclaimer

btrack is intended for personal practice with audio you have the right to use.
You are responsible for complying with copyright law and the terms of service
of any site you download from. The author is not affiliated with yt-dlp,
audio-separator or Demucs.

