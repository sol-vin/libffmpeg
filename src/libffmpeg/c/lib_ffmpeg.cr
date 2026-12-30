{% if flag?(:win32) %}
  @[Link(ldflags: "\"#{__DIR__}/../../../rsrc/windows-x86_64/ffmpeg_crystal.lib\" z.lib bcrypt.lib")]
{% elsif flag?(:linux) %}
  @[Link(ldflags: "\"#{__DIR__}/../../../rsrc/linux-x86_64/libffmpeg_crystal.a\" -lz -lm -lpthread")]
{% elsif flag?(:darwin) %}
  @[Link(ldflags: "\"#{__DIR__}/../../../rsrc/macos/libffmpeg_crystal.a\" -lz -lm -lpthread -liconv")]
{% end %}
lib LibFFmpeg
  type AudioStream = Void*
  type VideoStream = Void*

  SCALE_POINT    = 0
  SCALE_BILINEAR = 1
  SCALE_BICUBIC  = 2
  SCALE_AREA     = 3
  SCALE_LANCZOS  = 4

  enum AVMediaType
    UNKNOWN    = -1
    VIDEO      =  0
    AUDIO      =  1
    DATA       =  2
    SUBTITLE   =  3
    ATTACHMENT =  4
    NB         =  5
  end

  struct AVRational
    num : LibC::Int
    den : LibC::Int
  end

  fun version = ffmpeg_crystal_version : LibC::Char*
  fun free = ffmpeg_crystal_free(ptr : Void*) : Void

  fun probe_json = ffmpeg_crystal_probe_json(
    path : LibC::Char*,
    out_json : LibC::Char**,
    out_len : LibC::SizeT*,
  ) : LibC::Int

  fun decode_image_rgba = ffmpeg_crystal_decode_image_rgba(
    path : LibC::Char*,
    target_w : LibC::Int,
    target_h : LibC::Int,
    scale_algo : LibC::Int,
    crop_x : LibC::Int,
    crop_y : LibC::Int,
    crop_w : LibC::Int,
    crop_h : LibC::Int,
    crop_square : LibC::Int,
    prefer_attached_pic : LibC::Int,
    seek_sec : LibC::Double,
    out_rgba : UInt8**,
    out_w : LibC::Int*,
    out_h : LibC::Int*,
  ) : LibC::Int

  fun decode_image_memory_rgba = ffmpeg_crystal_decode_image_memory_rgba(
    data : UInt8*,
    data_len : LibC::SizeT,
    target_w : LibC::Int,
    target_h : LibC::Int,
    scale_algo : LibC::Int,
    out_rgba : UInt8**,
    out_w : LibC::Int*,
    out_h : LibC::Int*,
  ) : LibC::Int

  fun scale_rgba = ffmpeg_crystal_scale_rgba(
    src_rgba : UInt8*,
    src_w : LibC::Int,
    src_h : LibC::Int,
    dst_w : LibC::Int,
    dst_h : LibC::Int,
    scale_algo : LibC::Int,
    dst_rgba : UInt8*,
  ) : LibC::Int

  fun encode_png_file = ffmpeg_crystal_encode_png_file(
    output_path : LibC::Char*,
    rgba : UInt8*,
    width : LibC::Int,
    height : LibC::Int,
  ) : LibC::Int

  fun encode_png_memory = ffmpeg_crystal_encode_png_memory(
    rgba : UInt8*,
    width : LibC::Int,
    height : LibC::Int,
    out_png : UInt8**,
    out_len : LibC::SizeT*,
  ) : LibC::Int

  fun detect_opaque_crop = ffmpeg_crystal_detect_opaque_crop(
    path : LibC::Char*,
    alpha_threshold : LibC::Int,
    out_x : LibC::Int*,
    out_y : LibC::Int*,
    out_w : LibC::Int*,
    out_h : LibC::Int*,
    out_src_w : LibC::Int*,
    out_src_h : LibC::Int*,
  ) : LibC::Int

  fun audio_open = ffmpeg_crystal_audio_open(
    path : LibC::Char*,
    stream_index : LibC::Int,
    out_sample_rate : LibC::Int,
    out_channels : LibC::Int,
    start_sec : LibC::Double,
    duration_sec : LibC::Double,
    gain : LibC::Float,
  ) : AudioStream

  fun audio_read_s16le = ffmpeg_crystal_audio_read_s16le(
    st : AudioStream,
    dst_samples : Int16*,
    max_frames : LibC::Int,
  ) : LibC::Int

  fun audio_close = ffmpeg_crystal_audio_close(st : AudioStream) : Void

  fun video_open = ffmpeg_crystal_video_open(
    path : LibC::Char*,
    out_w : LibC::Int,
    out_h : LibC::Int,
    fps_num : LibC::Int,
    fps_den : LibC::Int,
    pix_mode : LibC::Int,
    letterbox : LibC::Int,
    scale_algo : LibC::Int,
    start_sec : LibC::Double,
    duration_sec : LibC::Double,
  ) : VideoStream

  fun video_read_frame = ffmpeg_crystal_video_read_frame(
    st : VideoStream,
    dst_pixels : UInt8*,
  ) : LibC::Int

  fun video_close = ffmpeg_crystal_video_close(st : VideoStream) : Void

  fun extract_subtitles_srt = ffmpeg_crystal_extract_subtitles_srt(
    path : LibC::Char*,
    stream_index : LibC::Int,
    out_srt : LibC::Char**,
    out_len : LibC::SizeT*,
  ) : LibC::Int

  fun transcode_mpeg2_m2v = ffmpeg_crystal_transcode_mpeg2_m2v(
    input_path : LibC::Char*,
    output_m2v_path : LibC::Char*,
    width : LibC::Int,
    height : LibC::Int,
    fps_num : LibC::Int,
    fps_den : LibC::Int,
    bitrate_kbps : LibC::Int,
    duration_sec : LibC::Double,
  ) : LibC::Int
end
