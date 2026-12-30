require "json"

module FFmpeg
  class Error < Exception
  end

  enum ScaleAlgo
    Point    = 0
    Bilinear = 1
    Bicubic  = 2
    Area     = 3
    Lanczos  = 4
  end

  record CropBox,
    x : Int32,
    y : Int32,
    width : Int32,
    height : Int32,
    src_width : Int32,
    src_height : Int32

  struct ProbeDisposition
    include JSON::Serializable

    getter default : Int32 = 0
    getter attached_pic : Int32 = 0
  end

  struct ProbeStream
    include JSON::Serializable

    getter index : Int32
    getter codec_type : String
    getter codec_name : String
    getter codec_long_name : String?
    getter width : Int32?
    getter height : Int32?
    getter pix_fmt : String?
    getter r_frame_rate : String?
    getter avg_frame_rate : String?
    getter sample_aspect_ratio : String?
    getter display_aspect_ratio : String?
    getter sample_rate : String?
    getter channels : Int32?
    getter bits_per_sample : Int32?
    getter bit_rate : String?
    getter nb_frames : String?
    getter duration : String?
    getter disposition : ProbeDisposition?
    getter tags : Hash(String, String)?

    def sample_rate_hz : Int32
      (@sample_rate || "0").to_i? || 0
    end

    def duration_seconds : Float64
      (@duration || "0").to_f64? || 0.0
    end
  end

  struct ProbeChapter
    include JSON::Serializable

    getter id : Int64
    getter start_time : String
    getter end_time : String
    getter tags : Hash(String, String)?
  end

  struct ProbeFormat
    include JSON::Serializable

    getter filename : String
    getter format_name : String?
    getter format_long_name : String?
    getter nb_streams : Int32 = 0
    getter duration : String = "0.0"
    getter bit_rate : String?
    getter size : String?
    getter tags : Hash(String, String)?

    def duration_seconds : Float64
      @duration.to_f64? || 0.0
    end

    def size_bytes : Int64
      (@size || "0").to_i64? || 0_i64
    end
  end

  struct ProbeResult
    include JSON::Serializable

    getter streams : Array(ProbeStream) = [] of ProbeStream
    getter chapters : Array(ProbeChapter) = [] of ProbeChapter
    getter format : ProbeFormat

    def primary_video : ProbeStream?
      @streams.find { |s| s.codec_type == "video" && (s.disposition.try(&.attached_pic) || 0) == 0 }
    end

    def primary_audio : ProbeStream?
      @streams.find { |s| s.codec_type == "audio" }
    end
  end
end
