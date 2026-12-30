require "json"
require "./libffmpeg/version"
require "./libffmpeg/c/lib_ffmpeg"
require "./libffmpeg/models"
require "./libffmpeg/image"
require "./libffmpeg/audio"
require "./libffmpeg/video"

module FFmpeg
  def self.available? : Bool
    !version.empty?
  end

  def self.version : String
    ptr = LibFFmpeg.version
    ptr.null? ? "" : String.new(ptr)
  end

  # Returns `ffprobe`-compatible UTF-8 JSON string for any container or media file.
  def self.probe_json(path : String) : String?
    return nil unless File.exists?(path)
    json_ptr = Pointer(LibC::Char).null
    json_len = LibC::SizeT.new(0)
    rc = LibFFmpeg.probe_json(path, pointerof(json_ptr), pointerof(json_len))
    return nil if rc != 0 || json_ptr.null?
    begin
      String.new(json_ptr.as(UInt8*), json_len.to_i)
    ensure
      LibFFmpeg.free(json_ptr.as(Void*))
    end
  end

  def self.probe_doc(path : String) : JSON::Any?
    raw = probe_json(path)
    return nil unless raw && !raw.empty?
    JSON.parse(raw) rescue nil
  end

  def self.probe(path : String) : ProbeResult
    raw = probe_json(path)
    raise Error.new("FFmpeg probe failed on '#{path}'") unless raw && !raw.empty?
    ProbeResult.from_json(raw)
  rescue ex : JSON::ParseException
    raise Error.new("Failed parsing FFmpeg probe JSON for '#{path}': #{ex.message}")
  end
end
