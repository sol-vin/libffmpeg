module FFmpeg
  module Video
    class FrameStream
      getter width : Int32
      getter height : Int32
      getter bytes_per_pixel : Int32
      getter frame_byte_size : Int32
      @handle : LibFFmpeg::VideoStream
      @closed : Bool = false

      def self.open(
        path : String,
        width : Int32,
        height : Int32,
        fps_num : Int32 = 24,
        fps_den : Int32 = 1,
        rgba : Bool = false,
        letterbox : Bool = true,
        scale : ScaleAlgo = ScaleAlgo::Bicubic,
        start_sec : Float64 = 0.0,
        duration_sec : Float64? = nil,
      ) : FrameStream?
        return nil unless File.exists?(path)
        pix_mode = rgba ? 1 : 0
        dur = duration_sec || 0.0
        h = LibFFmpeg.video_open(
          path,
          width,
          height,
          ::Math.max(1, fps_num),
          ::Math.max(1, fps_den),
          pix_mode,
          letterbox ? 1 : 0,
          scale.value,
          start_sec,
          dur
        )
        return nil if h.null?
        new(h, width, height, rgba ? 4 : 3)
      end

      def self.open(
        path : String,
        width : Int32,
        height : Int32,
        fps_num : Int32 = 24,
        fps_den : Int32 = 1,
        rgba : Bool = false,
        letterbox : Bool = true,
        scale : ScaleAlgo = ScaleAlgo::Bicubic,
        start_sec : Float64 = 0.0,
        duration_sec : Float64? = nil,
        &block : FrameStream -> T
      ) : T? forall T
        st = open(path, width, height, fps_num, fps_den, rgba, letterbox, scale, start_sec, duration_sec)
        return nil unless st
        begin
          yield st
        ensure
          st.close
        end
      end

      def initialize(@handle : LibFFmpeg::VideoStream, @width : Int32, @height : Int32, @bytes_per_pixel : Int32)
        @frame_byte_size = @width * @height * @bytes_per_pixel
      end

      def read_frame(dst_pixels : Bytes) : Bool
        return false if @closed || dst_pixels.size < @frame_byte_size
        LibFFmpeg.video_read_frame(@handle, dst_pixels.to_unsafe) == 1
      end

      def close : Nil
        return if @closed
        @closed = true
        LibFFmpeg.video_close(@handle) unless @handle.null?
      end
    end

    def self.transcode_mpeg2_m2v(
      input_path : String,
      output_m2v_path : String,
      width : Int32,
      height : Int32,
      fps_num : Int32,
      fps_den : Int32 = 1,
      bitrate_kbps : Int32 = 2000,
      duration_sec : Float64 = 0.0,
    ) : Bool
      return false unless File.exists?(input_path)
      Dir.mkdir_p(File.dirname(output_m2v_path))
      rc = LibFFmpeg.transcode_mpeg2_m2v(
        input_path,
        output_m2v_path,
        width,
        height,
        fps_num,
        fps_den,
        bitrate_kbps,
        duration_sec
      )
      rc == 0 && File.exists?(output_m2v_path) && File.size(output_m2v_path) > 0
    end
  end

  module Subtitle
    def self.extract_srt(path : String, stream_index : Int32 = -1) : String
      return "" unless File.exists?(path)
      srt_ptr = Pointer(LibC::Char).null
      srt_len = LibC::SizeT.new(0)
      rc = LibFFmpeg.extract_subtitles_srt(path, stream_index, pointerof(srt_ptr), pointerof(srt_len))
      return "" if rc != 0 || srt_ptr.null?
      begin
        String.new(srt_ptr.as(UInt8*), srt_len.to_i)
      ensure
        LibFFmpeg.free(srt_ptr.as(Void*))
      end
    end
  end
end
