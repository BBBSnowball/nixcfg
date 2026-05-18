{ ports, privateForHost, ... }:
{
  services.libretranslate = {
    enable = true;
    host = privateForHost.tailscale-ip;
    port = 5000;
    #disableWebUI = true;
    extraArgs.debug = true;
  };
}
