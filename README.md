# libffmpeg

[![CI](https://github.com/sol-vin/libffmpeg/actions/workflows/ci.yml/badge.svg)](https://github.com/sol-vin/libffmpeg/actions/workflows/ci.yml)
[![Crystal](https://img.shields.io/badge/crystal-%3E%3D%201.10.0-black.svg)](https://crystal-lang.org)
[![FFmpeg](https://img.shields.io/badge/FFmpeg-7.1.1%20LGPLv2.1%20Static-green.svg)](https://ffmpeg.org)
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)](https://github.com/sol-vin/libffmpeg/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Zero-CLI statically embedded **FFmpeg 7.1.1** (`libavformat`, `libavcodec`, `libswscale`, `libswresample`, `libavutil` — LGPLv2.1 configuration) bindings and high-level media engine for **Crystal** across **Windows (`x86_64` MSVC)**, **Linux (`x86_64`)**, **macOS (`arm64` / `x86_64`)**, and **WebAssembly (`wasm32-unknown-emscripten`)**.

Every binary compiled with `libffmpeg` is 100% self-contained: **no external `ffmpeg` or `ffprobe` CLI subprocesses** and **no `apt install libavcodec-dev`** required at runtime.

---

## Installation

Add `libffmpeg` to your `shard.yml`:

```yaml
dependencies:
  libffmpeg:
    github: sol-vin/libffmpeg
    branch: main
```

Run `shards install`. The cross-platform `scripts/postinstall.cr` hook automatically downloads the matching prebuilt static archive (`rsrc/<target>/`) from GitHub Releases (or builds from FFmpeg 7.1.1 source when `LIBFFMPEG_BUILD_FROM_SOURCE=1`).

To also fetch the `wasm32-emscripten` static archive during `shards install`:

```bash
LIBFFMPEG_WITH_WASM=1 shards install
```

---

## Quick Start

```crystal
require "libffmpeg"

puts FFmpeg.version # => "ffmpeg-7.1.1 (avformat=61.7.100 avcodec=61.19.101)"

# 1. In-process ffprobe-compatible media probing
info = FFmpeg.probe("cutscene.mp4")
if v = info.primary_video
  puts "Video: #{v.codec_name} #{v.width}x#{v.height} @ #{v.r_frame_rate}"
end

# 2. Image RGBA decoding, opaque crop detection, bottom-aligned sprite padding & PNG encoding
if crop = FFmpeg::Image.detect_opaque_crop("hero.png")
  puts "Opaque bounds: #{crop.width}x#{crop.height} at (#{crop.x}, #{crop.y})"
end

if tup = FFmpeg::Image.decode_rgba("texture.webp", target_w: 256, target_h: 256, scale: FFmpeg::ScaleAlgo::Lanczos)
  rgba, w, h = tup
  FFmpeg::Image.encode_png("texture_256.png", rgba, w, h)
end

# 3. Audio decoding & resampling (streaming IO, Int16 PCM, or normalized Float32)
samples_f32 = FFmpeg::Audio.decode_f32("music.ogg", sample_rate: 24_000, channels: 1)
puts "Decoded #{samples_f32.size} mono 24 kHz samples"

# 4. Constant-frame-rate video decoding & MPEG-2 (.m2v) transcoding
FFmpeg::Video::FrameStream.open("intro.mp4", width: 384, height: 288, fps_num: 24, rgba: true) do |vs|
  frame = Bytes.new(vs.frame_byte_size)
  while vs.read_frame(frame)
    # Process RGBA8888 frame
  end
end
```

---

## License

- Crystal bindings & C bridge (`src/`, `c_src/`, `scripts/`): **MIT License** (Copyright © 2026 `sol-vin`).
- Statically linked FFmpeg 7.1.1 libraries: **GNU Lesser General Public License (LGPL) v2.1+** (`--disable-gpl --disable-nonfree`).
