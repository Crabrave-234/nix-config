{ config, lib, ... }:

{
  options.modules.yt-dlp.enable = lib.mkEnableOption "yt-dlp with YouTube Music defaults";

  config = lib.mkIf config.modules.yt-dlp.enable {
    programs.yt-dlp = {
      enable = true;

      settings = {
        # Required for full YouTube support (deno is bundled by nixpkgs yt-dlp)
        js-runtimes = "deno";
        cookies-from-browser = "chromium+gnomekeyring";
        extractor-args = "youtube:player-client=web_music,default";
        format = "774/141/251/140/bestaudio";
        embed-metadata = true;
        embed-thumbnail = true;
        embed-chapters = true;
        mtime = false;
      };
    };
  };
}
