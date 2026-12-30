module FFmpeg
  module Audio
    # Constant-memory `IO` stream reading interleaved `s16le` PCM frames from `LibFFmpeg::AudioStream`.
    class Stream < IO
      getter channels : Int32
      getter sample_rate : Int32
      @handle : LibFFmpeg::AudioStream
      @closed : Bool = false
      @rem_bytes : Bytes = Bytes.empty

      def self.open(
        path : String,
        sample_rate : Int32 = 24_000,
        channels : Int32 = 2,
        stream_index : Int32 = -1,
        start_sec : Float64 = 0.0,
        duration_sec : Float64? = nil,
        gain : Float32 = 1.0_f32,
      ) : Stream?
        return nil unless File.exists?(path)
        ch = channels.clamp(1, 2)
        sr = sample_rate.clamp(4_000, 48_000)
        dur = duration_sec || 0.0
        h = LibFFmpeg.audio_open(path, stream_index, sr, ch, start_sec, dur, gain)
        return nil if h.null?
        new(h, sr, ch)
      end

      def self.open(
        path : String,
        sample_rate : Int32 = 24_000,
        channels : Int32 = 2,
        stream_index : Int32 = -1,
        start_sec : Float64 = 0.0,
        duration_sec : Float64? = nil,
        gain : Float32 = 1.0_f32,
        &block : Stream -> T
      ) : T? forall T
        st = open(path, sample_rate, channels, stream_index, start_sec, duration_sec, gain)
        return nil unless st
        begin
          yield st
        ensure
          st.close
        end
      end

      def initialize(@handle : LibFFmpeg::AudioStream, @sample_rate : Int32, @channels : Int32)
      end

      def read(slice : Bytes) : Int32
        return 0 if @closed || slice.empty?
        copied = 0

        if !@rem_bytes.empty?
          take = ::Math.min(slice.size, @rem_bytes.size)
          slice[0, take].copy_from(@rem_bytes[0, take])
          copied += take
          @rem_bytes = (take < @rem_bytes.size) ? @rem_bytes[take..] : Bytes.empty
          return copied if copied >= slice.size
        end

        frame_bytes = @channels * 2
        rem_len = slice.size - copied
        full_frames = rem_len // frame_bytes

        if full_frames > 0
          dst_i16 = (slice.to_unsafe + copied).as(Int16*)
          got_frames = LibFFmpeg.audio_read_s16le(@handle, dst_i16, full_frames)
          if got_frames > 0
            copied += got_frames * frame_bytes
          else
            return copied
          end
        end

        tail = slice.size - copied
        if tail > 0 && tail < frame_bytes
          tmp_frame = Bytes.new(frame_bytes)
          got = LibFFmpeg.audio_read_s16le(@handle, tmp_frame.to_unsafe.as(Int16*), 1)
          if got > 0
            slice[copied, tail].copy_from(tmp_frame[0, tail])
            copied += tail
            @rem_bytes = tmp_frame[tail..]
          end
        end

        copied
      end

      def write(slice : Bytes) : NoReturn
        raise IO::Error.new("FFmpeg::Audio::Stream is read-only")
      end

      def close : Nil
        return if @closed
        @closed = true
        LibFFmpeg.audio_close(@handle) unless @handle.null?
      end
    end

    # Decodes an audio stream to an in-memory interleaved `Slice(Int16)`.
    def self.decode_s16le(
      path : String,
      sample_rate : Int32 = 22_050,
      channels : Int32 = 1,
      stream_index : Int32 = -1,
      start_sec : Float64 = 0.0,
      duration_sec : Float64? = nil,
      gain : Float32 = 1.0_f32,
    ) : Slice(Int16)?
      mem = IO::Memory.new
      ok = Stream.open(
        path,
        sample_rate: sample_rate,
        channels: channels,
        stream_index: stream_index,
        start_sec: start_sec,
        duration_sec: duration_sec,
        gain: gain
      ) do |pcm|
        buf = Bytes.new(32_768)
        while (n = pcm.read(buf)) > 0
          mem.write(buf[0, n])
        end
        true
      end
      return nil unless ok && mem.size >= 2
      raw = mem.to_slice
      count = raw.size // 2
      out = Slice(Int16).new(count)
      count.times do |i|
        out[i] = IO::ByteFormat::LittleEndian.decode(Int16, raw[i * 2, 2])
      end
      out
    end

    # Decodes an audio stream to normalized `[-1.0_f32, +1.0_f32]` `Array(Float32)` samples.
    def self.decode_f32(
      path : String,
      sample_rate : Int32 = 24_000,
      channels : Int32 = 1,
      stream_index : Int32 = -1,
      start_sec : Float64 = 0.0,
      duration_sec : Float64? = nil,
      gain : Float32 = 1.0_f32,
    ) : Array(Float32)
      s16 = decode_s16le(
        path,
        sample_rate: sample_rate,
        channels: channels,
        stream_index: stream_index,
        start_sec: start_sec,
        duration_sec: duration_sec,
        gain: gain
      )
      return [] of Float32 unless s16 && !s16.empty?
      inv = (1.0_f32 / 32768.0_f32)
      Array(Float32).new(s16.size) { |i| (s16[i].to_f32 * inv).clamp(-1.0_f32, 1.0_f32) }
    end
  end
end
