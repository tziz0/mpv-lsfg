# mpv-lsfg

[![CI](https://github.com/tziz0/mpv-lsfg/actions/workflows/ci.yml/badge.svg)](https://github.com/tziz0/mpv-lsfg/actions/workflows/ci.yml)

Plays video in [mpv](https://mpv.io) with frame generation, and quietly falls back to
plain mpv whenever that would not work or would look worse. Also has eight of my video
shaders.

[lsfg-vk](https://lsfg-vk.dev) runs the frame generation of Lossless Scaling on Linux.
You need to own Lossless Scaling on Steam: neither it nor lsfg-vk is included here.

## Why a launcher

Frame generation for video only looks right if the screen's refresh rate is an exact
multiple of the video's frame rate. Otherwise the picture stutters more than before. So
`mpv-lsfg` finds out the frame rate first, then picks a profile and starts mpv inside
[gamescope](https://github.com/ValveSoftware/gamescope) at the matching refresh rate:

| Video | Frames | Refresh rate |
|---|---|---|
| 23.976 or 24 fps | x4 | 96 Hz |
| 25 fps | x4 | 100 Hz |
| 29.97 or 30 fps | x4 | 120 Hz |
| 50 fps | x2 | 100 Hz |
| 59.94 or 60 fps | x2 | 120 Hz |
| anything else | - | plain mpv |

The frame rate comes from `ffprobe` for files, the playlist for HLS streams, and
`yt-dlp` for web pages. Asking yt-dlp takes seconds, and mpv would ask it the same thing
again, so the launcher saves the answer and hands it to mpv through a small stand-in
script. The saved answer is used once and only for exactly the same question.

It plays plain on battery, for audio, webcams and still images, when the frame rate is
unknown, and when lsfg-vk is missing or its DLL is the wrong one (`lsfg-dll-check`).
`--lsfg-dry-run` shows the decision without playing:

```console
$ mpv-lsfg --lsfg-dry-run film.mkv
target=film.mkv
fps=23.976
profile=lsvkmpv24
multiplier=4
refresh=96
mode=gamescope
```

## Install

Needs mpv, gamescope, ffmpeg and lsfg-vk 2. For web video, also yt-dlp and curl.

```bash
./install.sh              # or --as-mpv to use it for everything that starts mpv
```

Then copy what you need from `config/`: the lsfg-vk profiles, the mpv settings, and
`config.env` for screen size, GPU choice and laptops with two GPUs.

## Shaders

Written by me with AI help, for mpv's `gpu-next` output.

| File | What it does |
|---|---|
| `luma_fit_pre` | Shrinks video larger than the screen before other shaders run |
| `deblock_dehalo` | Removes compression blocks and ringing around edges |
| `luma_fit` | Brings the result of an upscaler to screen size |
| `chroma_resite` | Aligns colour with brightness after `luma_fit_pre` |
| `chroma_pop` | Cleans and sharpens colour along edges |
| `scene_grade` | Tone and contrast that adapt to each scene |
| `filmic_grade` | A fixed film-like look, instead of `scene_grade` |
| `panel_gamut` | Corrects colours for a laptop panel with a small colour range |

**`panel_gamut` holds the numbers for one particular panel.** On another screen it makes
colours wrong. It is off in the example config. The two graders use the same numbers, but
only as a limit on how far they may push colour.

In my own setup, shaders by others fill the gaps in the chain. They are not copied here:
[RAVU](https://github.com/bjin/mpv-prescalers),
[AiUpscale](https://github.com/Alexkral/AviSynthAiUpscale),
[CfL](https://github.com/Artoriuz/glsl-chroma-from-luma-prediction) and
[AMD CAS](https://gist.github.com/agyild/bbb4e58298b2f86aa24da3032a0d2ee6).

## Limits

- I use it on one laptop, with an Intel and an NVIDIA GPU, a 1080p 144 Hz screen and
  Hyprland. Other combinations are untested.
- gamescope crashes on exit in this setup, after mpv has closed normally. The launcher
  hides that one case and passes on every real error.
- If you change `ytdl-format` or `ytdl-raw-options` in an mpv profile instead of the main
  part of `mpv.conf`, yt-dlp runs twice. Nothing else breaks.

## Tests

```bash
python -m unittest discover -s tests -v   # decisions, exit codes, the yt-dlp hand-over
tests/shaders.sh                          # compiles and runs each shader in mpv
```

Both run in CI. The first uses stand-ins for gamescope and mpv, plus the real mpv to check
the yt-dlp hand-over. The second draws on the CPU, so it shows that the shaders run, not
how they look. Frame generation itself needs a GPU and Lossless Scaling and is not tested
there.

---

Taken from my own machine, with settings specific to it removed. Built with the help of
AI coding assistants. MIT license.
