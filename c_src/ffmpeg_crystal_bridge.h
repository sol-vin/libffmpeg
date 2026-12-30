#ifndef FFMPEG_CRYSTAL_BRIDGE_H
#define FFMPEG_CRYSTAL_BRIDGE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct FFmpegCrystalAudioStream FFmpegCrystalAudioStream;
typedef struct FFmpegCrystalVideoStream FFmpegCrystalVideoStream;

/* Scale algorithm constants */
#define FFMPEG_CRYSTAL_SCALE_POINT    0
#define FFMPEG_CRYSTAL_SCALE_BILINEAR 1
#define FFMPEG_CRYSTAL_SCALE_BICUBIC  2
#define FFMPEG_CRYSTAL_SCALE_AREA     3
#define FFMPEG_CRYSTAL_SCALE_LANCZOS  4

/* Returns static embedded libavcodec/libavformat version string */
const char* ffmpeg_crystal_version(void);

/* Frees any heap buffer returned by ffmpeg_crystal_* functions */
void ffmpeg_crystal_free(void* ptr);

/* Probes container, streams, tags, disposition, and chapters into ffprobe-compatible UTF-8 JSON.
   Returns 0 on success (caller frees *out_json via ffmpeg_crystal_free), < 0 on error. */
int ffmpeg_crystal_probe_json(const char* path, char** out_json, size_t* out_len);

/* Decodes an image file (PNG, JPEG, WebP, TGA, BMP, GIF, TIFF) or embedded audio/video cover art
   (when prefer_attached_pic != 0) or video frame at seek_sec (when seek_sec >= 0) to RGBA8888. */
int ffmpeg_crystal_decode_image_rgba(
    const char* path,
    int target_w,
    int target_h,
    int scale_algo,
    int crop_x,
    int crop_y,
    int crop_w,
    int crop_h,
    int crop_square,
    int prefer_attached_pic,
    double seek_sec,
    uint8_t** out_rgba,
    int* out_w,
    int* out_h
);

/* Decodes an image from an in-memory byte buffer (PNG, JPEG, WebP, TGA, BMP, GIF) to RGBA8888. */
int ffmpeg_crystal_decode_image_memory_rgba(
    const uint8_t* data,
    size_t data_len,
    int target_w,
    int target_h,
    int scale_algo,
    uint8_t** out_rgba,
    int* out_w,
    int* out_h
);

/* Scales an in-memory RGBA8888 buffer (src_w x src_h) into preallocated dst_rgba (dst_w x dst_h)
   using libswscale (Point, Bilinear, Bicubic, Area, Lanczos). Returns 0 on success, < 0 on error. */
int ffmpeg_crystal_scale_rgba(
    const uint8_t* src_rgba,
    int src_w,
    int src_h,
    int dst_w,
    int dst_h,
    int scale_algo,
    uint8_t* dst_rgba
);

/* Encodes an RGBA8888 pixel buffer to a PNG file on disk. Returns 0 on success, < 0 on error. */
int ffmpeg_crystal_encode_png_file(
    const char* output_path,
    const uint8_t* rgba,
    int width,
    int height
);

/* Encodes an RGBA8888 pixel buffer to an in-memory PNG buffer (caller frees *out_png). */
int ffmpeg_crystal_encode_png_memory(
    const uint8_t* rgba,
    int width,
    int height,
    uint8_t** out_png,
    size_t* out_len
);

/* Computes tight non-transparent bounding box (alpha > alpha_threshold) of an image file. */
int ffmpeg_crystal_detect_opaque_crop(
    const char* path,
    int alpha_threshold,
    int* out_x,
    int* out_y,
    int* out_w,
    int* out_h,
    int* out_src_w,
    int* out_src_h
);

/* Streaming S16LE Audio Resampler / Decoder */
FFmpegCrystalAudioStream* ffmpeg_crystal_audio_open(
    const char* path,
    int stream_index,
    int out_sample_rate,
    int out_channels,
    double start_sec,
    double duration_sec,
    float gain
);

int ffmpeg_crystal_audio_read_s16le(
    FFmpegCrystalAudioStream* st,
    int16_t* dst_samples,
    int max_frames
);

void ffmpeg_crystal_audio_close(FFmpegCrystalAudioStream* st);

/* Streaming Constant-Frame-Rate (CFR) Video Decoder
   - pix_mode: 0 = RGB24 (3 bytes/px), 1 = RGBA32 (4 bytes/px)
   - letterbox: 1 = preserve DAR/SAR & center-pad black bars to (out_w, out_h), 0 = stretch */
FFmpegCrystalVideoStream* ffmpeg_crystal_video_open(
    const char* path,
    int out_w,
    int out_h,
    int fps_num,
    int fps_den,
    int pix_mode,
    int letterbox,
    int scale_algo,
    double start_sec,
    double duration_sec
);

int ffmpeg_crystal_video_read_frame(
    FFmpegCrystalVideoStream* st,
    uint8_t* dst_pixels
);

void ffmpeg_crystal_video_close(FFmpegCrystalVideoStream* st);

/* Extracts embedded container subtitle stream into UTF-8 SubRip (.srt) text. */
int ffmpeg_crystal_extract_subtitles_srt(
    const char* path,
    int stream_index,
    char** out_srt,
    size_t* out_len
);

/* Transcodes video track of input_path into an MPEG-2 elementary video stream (.m2v). */
int ffmpeg_crystal_transcode_mpeg2_m2v(
    const char* input_path,
    const char* output_m2v_path,
    int width,
    int height,
    int fps_num,
    int fps_den,
    int bitrate_kbps,
    double duration_sec
);

/* Backward-compatible C symbol aliases for Citrine WebAssembly SIDE_MODULE=2 hosts */
typedef FFmpegCrystalAudioStream CitrineAudioStream;
typedef FFmpegCrystalVideoStream CitrineVideoStream;
const char* citrine_media_version(void);
void citrine_media_free(void* ptr);
int citrine_media_probe_json(const char* path, char** out_json, size_t* out_len);
int citrine_media_decode_image_rgba(const char* path, int target_w, int target_h, int scale_algo, int crop_x, int crop_y, int crop_w, int crop_h, int crop_square, int prefer_attached_pic, double seek_sec, uint8_t** out_rgba, int* out_w, int* out_h);
int citrine_media_decode_image_memory_rgba(const uint8_t* data, size_t data_len, int target_w, int target_h, int scale_algo, uint8_t** out_rgba, int* out_w, int* out_h);
int citrine_media_encode_png_file(const char* output_path, const uint8_t* rgba, int width, int height);
int citrine_media_detect_opaque_crop(const char* path, int alpha_threshold, int* out_x, int* out_y, int* out_w, int* out_h, int* out_src_w, int* out_src_h);
CitrineAudioStream* citrine_media_audio_open(const char* path, int stream_index, int out_sample_rate, int out_channels, double start_sec, double duration_sec, float gain);
int citrine_media_audio_read_s16le(CitrineAudioStream* st, int16_t* dst_samples, int max_frames);
void citrine_media_audio_close(CitrineAudioStream* st);
CitrineVideoStream* citrine_media_video_open(const char* path, int out_w, int out_h, int fps_num, int fps_den, int pix_mode, int letterbox, int scale_algo, double start_sec, double duration_sec);
int citrine_media_video_read_frame(CitrineVideoStream* st, uint8_t* dst_pixels);
void citrine_media_video_close(CitrineVideoStream* st);
int citrine_media_extract_subtitles_srt(const char* path, int stream_index, char** out_srt, size_t* out_len);
int citrine_media_transcode_mpeg2_m2v(const char* input_path, const char* output_m2v_path, int width, int height, int fps_num, int fps_den, int bitrate_kbps, double duration_sec);

#ifdef __cplusplus
}
#endif

#endif /* FFMPEG_CRYSTAL_BRIDGE_H */
