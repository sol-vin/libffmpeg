module FFmpeg
  module Image
    # Decodes an image file (PNG, JPEG, WebP, TGA, BMP, GIF, TIFF) or embedded cover art
    # or video timestamp frame into tight RGBA8888 bytes `{bytes, width, height}`.
    def self.decode_rgba(
      path : String,
      target_w : Int32 = 0,
      target_h : Int32 = 0,
      scale : ScaleAlgo = ScaleAlgo::Lanczos,
      crop_x : Int32 = 0,
      crop_y : Int32 = 0,
      crop_w : Int32 = 0,
      crop_h : Int32 = 0,
      crop_square : Bool = false,
      prefer_attached_pic : Bool = false,
      seek_sec : Float64 = -1.0,
    ) : Tuple(Bytes, Int32, Int32)?
      return nil unless File.exists?(path)
      rgba_ptr = Pointer(UInt8).null
      out_w = 0
      out_h = 0
      rc = LibFFmpeg.decode_image_rgba(
        path,
        target_w,
        target_h,
        scale.value,
        crop_x,
        crop_y,
        crop_w,
        crop_h,
        crop_square ? 1 : 0,
        prefer_attached_pic ? 1 : 0,
        seek_sec,
        pointerof(rgba_ptr),
        pointerof(out_w),
        pointerof(out_h)
      )
      return nil if rc != 0 || rgba_ptr.null? || out_w <= 0 || out_h <= 0
      begin
        byte_count = out_w * out_h * 4
        copy = Bytes.new(byte_count)
        copy.copy_from(Slice.new(rgba_ptr, byte_count))
        {copy, out_w, out_h}
      ensure
        LibFFmpeg.free(rgba_ptr.as(Void*))
      end
    end

    # Decodes an image from in-memory bytes (PNG, JPEG, WebP, TGA, BMP, GIF) to RGBA8888.
    def self.decode_memory_rgba(
      bytes : Bytes,
      target_w : Int32 = 0,
      target_h : Int32 = 0,
      scale : ScaleAlgo = ScaleAlgo::Lanczos,
    ) : Tuple(Bytes, Int32, Int32)?
      return nil if bytes.empty?
      rgba_ptr = Pointer(UInt8).null
      out_w = 0
      out_h = 0
      rc = LibFFmpeg.decode_image_memory_rgba(
        bytes.to_unsafe,
        LibC::SizeT.new(bytes.size),
        target_w,
        target_h,
        scale.value,
        pointerof(rgba_ptr),
        pointerof(out_w),
        pointerof(out_h)
      )
      return nil if rc != 0 || rgba_ptr.null? || out_w <= 0 || out_h <= 0
      begin
        byte_count = out_w * out_h * 4
        copy = Bytes.new(byte_count)
        copy.copy_from(Slice.new(rgba_ptr, byte_count))
        {copy, out_w, out_h}
      ensure
        LibFFmpeg.free(rgba_ptr.as(Void*))
      end
    end

    # Scales an in-memory RGBA8888 buffer `(src_w x src_h)` to `(dst_w x dst_h)` using `libswscale`.
    def self.scale_rgba(
      src_rgba : Bytes,
      src_w : Int32,
      src_h : Int32,
      dst_w : Int32,
      dst_h : Int32,
      scale : ScaleAlgo = ScaleAlgo::Lanczos,
    ) : Bytes?
      return nil if src_w <= 0 || src_h <= 0 || dst_w <= 0 || dst_h <= 0
      return nil if src_rgba.size < src_w * src_h * 4
      dst = Bytes.new(dst_w * dst_h * 4)
      rc = LibFFmpeg.scale_rgba(src_rgba.to_unsafe, src_w, src_h, dst_w, dst_h, scale.value, dst.to_unsafe)
      rc == 0 ? dst : nil
    end

    # Decodes an image and contain-pads it onto an `(out_w, out_h)` RGBA8888 canvas with configurable
    # alignment (`align_x = 0.5` centered, `align_y = 0.5` centered or `1.0` bottom-aligned).
    def self.contain_pad_rgba(
      path : String,
      out_w : Int32,
      out_h : Int32,
      scale : ScaleAlgo = ScaleAlgo::Lanczos,
      crop_x : Int32 = 0,
      crop_y : Int32 = 0,
      crop_w : Int32 = 0,
      crop_h : Int32 = 0,
      align_x : Float64 = 0.5,
      align_y : Float64 = 0.5,
      pad_rgba : StaticArray(UInt8, 4) = StaticArray[0_u8, 0_u8, 0_u8, 0_u8],
    ) : Bytes?
      raw_tup = decode_rgba(
        path,
        target_w: 0,
        target_h: 0,
        scale: ScaleAlgo::Point,
        crop_x: crop_x,
        crop_y: crop_y,
        crop_w: crop_w,
        crop_h: crop_h
      )
      return nil unless raw_tup
      _, src_w, src_h = raw_tup
      return nil if src_w <= 0 || src_h <= 0

      ratio = ::Math.min(out_w.to_f64 / src_w.to_f64, out_h.to_f64 / src_h.to_f64)
      inner_w = (src_w.to_f64 * ratio).round.to_i.clamp(1, out_w)
      inner_h = (src_h.to_f64 * ratio).round.to_i.clamp(1, out_h)

      scaled_tup = decode_rgba(
        path,
        target_w: inner_w,
        target_h: inner_h,
        scale: scale,
        crop_x: crop_x,
        crop_y: crop_y,
        crop_w: crop_w,
        crop_h: crop_h
      )
      return nil unless scaled_tup
      inner_rgba, iw, ih = scaled_tup
      return inner_rgba if iw == out_w && ih == out_h

      canvas = Bytes.new(out_w * out_h * 4)
      if pad_rgba[0] != 0_u8 || pad_rgba[1] != 0_u8 || pad_rgba[2] != 0_u8 || pad_rgba[3] != 0_u8
        (out_w * out_h).times do |i|
          o = i << 2
          canvas[o] = pad_rgba[0]
          canvas[o + 1] = pad_rgba[1]
          canvas[o + 2] = pad_rgba[2]
          canvas[o + 3] = pad_rgba[3]
        end
      end

      ox = ((out_w - iw).to_f64 * align_x.clamp(0.0, 1.0)).round.to_i.clamp(0, out_w - iw)
      oy = ((out_h - ih).to_f64 * align_y.clamp(0.0, 1.0)).round.to_i.clamp(0, out_h - ih)
      ih.times do |y|
        src_off = y * iw * 4
        dst_off = ((oy + y) * out_w + ox) * 4
        canvas[dst_off, iw * 4].copy_from(inner_rgba[src_off, iw * 4])
      end
      canvas
    end

    # Places native-sized source image pixels onto a `(canvas_w, canvas_h)` canvas at `(align_x, align_y)`
    # without pre-scaling, then scales that padded canvas to `(target_w, target_h)` — ideal for uniform
    # sprite-sheet cells (`pad=canvas_w:canvas_h:(ow-iw)/2:(oh-ih),scale=target_w:target_h`).
    def self.pad_canvas_and_scale_rgba(
      path : String,
      canvas_w : Int32,
      canvas_h : Int32,
      target_w : Int32,
      target_h : Int32,
      scale : ScaleAlgo = ScaleAlgo::Lanczos,
      align_x : Float64 = 0.5,
      align_y : Float64 = 1.0,
    ) : Bytes?
      tup = decode_rgba(path, scale: ScaleAlgo::Point)
      return nil unless tup
      src_rgba, sw, sh = tup
      return nil if sw <= 0 || sh <= 0

      cw = ::Math.max(canvas_w, sw)
      ch = ::Math.max(canvas_h, sh)
      padded = Bytes.new(cw * ch * 4, 0_u8)
      ox = ((cw - sw).to_f64 * align_x.clamp(0.0, 1.0)).round.to_i.clamp(0, cw - sw)
      oy = ((ch - sh).to_f64 * align_y.clamp(0.0, 1.0)).round.to_i.clamp(0, ch - sh)
      sh.times do |y|
        padded[((oy + y) * cw + ox) * 4, sw * 4].copy_from(src_rgba[y * sw * 4, sw * 4])
      end
      scale_rgba(padded, cw, ch, target_w, target_h, scale)
    end

    def self.encode_png(output_path : String, rgba : Bytes, width : Int32, height : Int32) : Bool
      return false if width <= 0 || height <= 0 || rgba.size < width * height * 4
      Dir.mkdir_p(File.dirname(output_path))
      LibFFmpeg.encode_png_file(output_path, rgba.to_unsafe, width, height) == 0
    end

    def self.encode_png_memory(rgba : Bytes, width : Int32, height : Int32) : Bytes?
      return nil if width <= 0 || height <= 0 || rgba.size < width * height * 4
      png_ptr = Pointer(UInt8).null
      png_len = LibC::SizeT.new(0)
      rc = LibFFmpeg.encode_png_memory(rgba.to_unsafe, width, height, pointerof(png_ptr), pointerof(png_len))
      return nil if rc != 0 || png_ptr.null? || png_len == 0
      begin
        copy = Bytes.new(png_len.to_i)
        copy.copy_from(Slice.new(png_ptr, png_len.to_i))
        copy
      ensure
        LibFFmpeg.free(png_ptr.as(Void*))
      end
    end

    def self.extract_cover_png(audio_path : String, output_png_path : String) : Bool
      tup = decode_rgba(audio_path, prefer_attached_pic: true)
      return false unless tup
      rgba, w, h = tup
      encode_png(output_png_path, rgba, w, h)
    end

    def self.detect_opaque_crop(path : String, alpha_threshold : UInt8 = 16_u8) : CropBox?
      return nil unless File.exists?(path)
      cx = 0
      cy = 0
      cw = 0
      ch = 0
      sw = 0
      sh = 0
      rc = LibFFmpeg.detect_opaque_crop(
        path,
        alpha_threshold.to_i32,
        pointerof(cx),
        pointerof(cy),
        pointerof(cw),
        pointerof(ch),
        pointerof(sw),
        pointerof(sh)
      )
      return nil if rc != 0 || cw <= 0 || ch <= 0
      CropBox.new(cx, cy, cw, ch, sw, sh)
    end
  end
end
