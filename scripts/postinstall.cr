require "file_utils"
require "../src/libffmpeg/version"

module LibFFmpegPostinstall
  REPO_SLUG = ENV["LIBFFMPEG_RELEASE_REPO"]? || "sol-vin/libffmpeg"

  def self.host_target : String
    {% if flag?(:win32) %}
      "windows-x86_64"
    {% elsif flag?(:darwin) %}
      "macos"
    {% else %}
      "linux-x86_64"
    {% end %}
  end

  def self.archive_filename_for(target : String) : String
    target == "windows-x86_64" ? "ffmpeg_crystal.lib" : "libffmpeg_crystal.a"
  end

  def self.valid_archive?(path : String) : Bool
    File.file?(path) && File.size(path) > 1_000_000
  end

  def self.download_prebuilt(repo_root : String, target : String) : Bool
    out_dir = File.join(repo_root, "rsrc", target)
    FileUtils.mkdir_p(out_dir)
    dest_file = File.join(out_dir, archive_filename_for(target))
    return true if valid_archive?(dest_file)

    tar_name = "libffmpeg-v#{FFmpeg::VERSION}-#{target}.tar.gz"
    url = "https://github.com/#{REPO_SLUG}/releases/download/v#{FFmpeg::VERSION}/#{tar_name}"
    tmp_tar = File.join(out_dir, "#{tar_name}.tmp")

    puts "[libffmpeg] Downloading prebuilt static archive #{tar_name}..."
    sys_root = ENV["SystemRoot"]? || "C:\\Windows"
    win_curl = File.join(sys_root, "System32", "curl.exe")
    win_tar = File.join(sys_root, "System32", "tar.exe")
    curl_bin = {% if flag?(:win32) %} (File.exists?(win_curl) ? win_curl : "curl.exe") {% else %} "curl" {% end %}
    tar_bin = {% if flag?(:win32) %} (File.exists?(win_tar) ? win_tar : "tar.exe") {% else %} "tar" {% end %}

    st = Process.run(
      curl_bin,
      ["-f", "-s", "-S", "-L", "--retry", "3", "-o", tmp_tar, url],
      output: Process::Redirect::Inherit,
      error: Process::Redirect::Inherit
    )
    unless st.success? && File.file?(tmp_tar) && File.size(tmp_tar) > 500_000
      File.delete(tmp_tar) if File.exists?(tmp_tar)
      return false
    end

    ex = Process.run(
      tar_bin,
      ["-xzf", tmp_tar, "-C", out_dir],
      output: Process::Redirect::Inherit,
      error: Process::Redirect::Inherit
    )
    File.delete(tmp_tar) if File.exists?(tmp_tar)
    ex.success? && valid_archive?(dest_file)
  rescue
    false
  end

  def self.build_from_source(repo_root : String, target : String) : Bool
    puts "[libffmpeg] Building static FFmpeg 7.1.1 archive from source for #{target}..."
    {% if flag?(:win32) %}
      script = File.join(repo_root, "scripts", "build_static.ps1")
      st = Process.run(
        "powershell",
        ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, "-Target", target],
        chdir: repo_root,
        output: Process::Redirect::Inherit,
        error: Process::Redirect::Inherit
      )
      st.success?
    {% else %}
      script = File.join(repo_root, "scripts", "build_static.sh")
      st = Process.run(
        "bash",
        [script, target],
        chdir: repo_root,
        output: Process::Redirect::Inherit,
        error: Process::Redirect::Inherit
      )
      st.success?
    {% end %}
  end

  def self.ensure_target!(repo_root : String, target : String) : Nil
    dest_file = File.join(repo_root, "rsrc", target, archive_filename_for(target))
    return if valid_archive?(dest_file)

    force_source = ENV["LIBFFMPEG_BUILD_FROM_SOURCE"]? == "1"
    if !force_source && download_prebuilt(repo_root, target)
      puts "[libffmpeg] Installed prebuilt #{target}/#{File.basename(dest_file)} (#{File.size(dest_file)} bytes)."
      return
    end

    unless build_from_source(repo_root, target) && valid_archive?(dest_file)
      STDERR.puts "[libffmpeg] ERROR: Failed to install or build #{dest_file}"
      exit 1
    end
  end

  def self.run : Nil
    return if ENV["LIBFFMPEG_SKIP_POSTINSTALL"]? == "1"
    repo_root = File.expand_path("..", __DIR__)
    targets = [host_target]
    if ENV["LIBFFMPEG_WITH_WASM"]? == "1"
      targets << "wasm32-emscripten"
    end
    if extra = ENV["LIBFFMPEG_TARGETS"]?
      extra.split(',').map(&.strip).reject(&.empty?).each do |t|
        targets << t unless targets.includes?(t)
      end
    end
    targets.each { |t| ensure_target!(repo_root, t) }
  end
end

LibFFmpegPostinstall.run
