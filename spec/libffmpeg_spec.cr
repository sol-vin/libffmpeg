require "./spec_helper"
require "file_utils"

private def write_test_wav(path : String, sample_rate : Int32 = 24_000, frames : Int32 = 4_800, freq_hz : Float64 = 440.0) : Nil
  File.open(path, "wb") do |io|
    data_bytes = frames * 2
    io.write("RIFF".to_slice)
    io.write_bytes((36 + data_bytes).to_u32, IO::ByteFormat::LittleEndian)
    io.write("WAVEfmt ".to_slice)
    io.write_bytes(16_u32, IO::ByteFormat::LittleEndian)
    io.write_bytes(1_u16, IO::ByteFormat::LittleEndian) # PCM
    io.write_bytes(1_u16, IO::ByteFormat::LittleEndian) # Mono
    io.write_bytes(sample_rate.to_u32, IO::ByteFormat::LittleEndian)
    io.write_bytes((sample_rate * 2).to_u32, IO::ByteFormat::LittleEndian)
    io.write_bytes(2_u16, IO::ByteFormat::LittleEndian)
    io.write_bytes(16_u16, IO::ByteFormat::LittleEndian)
    io.write("data".to_slice)
    io.write_bytes(data_bytes.to_u32, IO::ByteFormat::LittleEndian)

    frames.times do |i|
      t = i.to_f64 / sample_rate.to_f64
      v = (::Math.sin(2.0 * ::Math::PI * freq_hz * t) * 20_000.0).round.to_i16
      io.write_bytes(v, IO::ByteFormat::LittleEndian)
    end
  end
end

describe FFmpeg do
  it "reports embedded FFmpeg 7.1.1 version without external ffmpeg CLI" do
    FFmpeg.available?.should be_true
    FFmpeg.version.should contain("ffmpeg-7.1")
    FFmpeg.version.should contain("avformat=")
    FFmpeg.version.should contain("avcodec=")
  end

  it "encodes PNG to disk & memory, probes dimensions, detects opaque crop, and scales/pads RGBA" do
    tmp_dir = File.join(Dir.tempdir, "libffmpeg_spec_#{Process.pid}")
    FileUtils.mkdir_p(tmp_dir)
    begin
      w = 32
      h = 24
      rgba = Bytes.new(w * h * 4, 0_u8)
      # Draw an opaque 12x10 red/gold sprite box at (x=8..19, y=6..15)
      (6...16).each do |y|
        (8...20).each do |x|
          off = (y * w + x) * 4
          rgba[off] = 240_u8
          rgba[off + 1] = 180_u8
          rgba[off + 2] = 32_u8
          rgba[off + 3] = 255_u8
        end
      end

      png_mem = FFmpeg::Image.encode_png_memory(rgba, w, h)
      png_mem.should_not be_nil
      mem_bytes = png_mem.not_nil!
      mem_bytes[0, 4].should eq(Bytes[0x89, 0x50, 0x4E, 0x47])

      dec_mem = FFmpeg::Image.decode_memory_rgba(mem_bytes)
      dec_mem.should_not be_nil
      _, mw, mh = dec_mem.not_nil!
      mw.should eq(w)
      mh.should eq(h)

      png_path = File.join(tmp_dir, "sprite.png")
      FFmpeg::Image.encode_png(png_path, rgba, w, h).should be_true

      probe = FFmpeg.probe(png_path)
      vstream = probe.primary_video
      vstream.should_not be_nil
      vstream.not_nil!.width.should eq(w)
      vstream.not_nil!.height.should eq(h)

      crop = FFmpeg::Image.detect_opaque_crop(png_path)
      crop.should_not be_nil
      cb = crop.not_nil!
      cb.x.should eq(8)
      cb.y.should eq(6)
      cb.width.should eq(12)
      cb.height.should eq(10)
      cb.src_width.should eq(w)
      cb.src_height.should eq(h)

      # Bottom-aligned pad + scale test
      cell = FFmpeg::Image.pad_canvas_and_scale_rgba(png_path, 64, 64, 32, 32, FFmpeg::ScaleAlgo::Point, align_x: 0.5, align_y: 1.0)
      cell.should_not be_nil
      cell.not_nil!.size.should eq(32 * 32 * 4)
    ensure
      FileUtils.rm_rf(tmp_dir)
    end
  end

  it "probes and resamples audio streams to both s16le and normalized f32" do
    tmp_dir = File.join(Dir.tempdir, "libffmpeg_audio_#{Process.pid}")
    FileUtils.mkdir_p(tmp_dir)
    begin
      wav_path = File.join(tmp_dir, "tone.wav")
      write_test_wav(wav_path, sample_rate: 24_000, frames: 4_800, freq_hz: 440.0)

      probe = FFmpeg.probe(wav_path)
      astream = probe.primary_audio
      astream.should_not be_nil
      astream.not_nil!.sample_rate_hz.should eq(24_000)
      astream.not_nil!.channels.should eq(1)

      s16 = FFmpeg::Audio.decode_s16le(wav_path, sample_rate: 12_000, channels: 1)
      s16.should_not be_nil
      s16.not_nil!.size.should be_close(2_400, 32)

      f32 = FFmpeg::Audio.decode_f32(wav_path, sample_rate: 24_000, channels: 1)
      f32.size.should be_close(4_800, 32)
      peak = f32.max_of(&.abs)
      peak.should be > 0.5_f32
      peak.should be <= 1.0_f32
    ensure
      FileUtils.rm_rf(tmp_dir)
    end
  end
end
