{ lib, pkgs, config, domain, ports, reverse_proxy_ip, ... }:
let
  hostName = "cloud.${domain}";
  port = ports.omas-nextcloud.port;
in
{
  services.nginx.virtualHosts.${hostName} = {
    listen = [
      { addr = "0.0.0.0"; inherit port; }
    ];
  };

  services.nextcloud = {
    enable = true;
    autoUpdateApps.enable = true;

    # "To create an admin user after the installation, use nextcloud-occ user:add <username> and nextcloud-occ group:adduser admin <username>."
    #config.adminpassFile = "secret_nextcloud-admin-password";
    secretFile = "secret_nextcloud-config";

    # We have to manually specify the version, so we can ensure that migrations run between major upgrades.
    package = pkgs.nextcloud35;

    hostName = hostName;

    # not needed and should be more secure without it
    # -> Well, could be useful here.
    #enableImagemagick = false;

    #NOTE We also need this on mailinabox:
    #  # cat /etc/nginx/site-${hostName}-https.conf.d/large-body.conf
    #  client_max_body_size 100M;
    maxUploadSize = "100M";

    config = {
      dbhost = "/run/postgresql";
      dbtype = "pgsql";
    };

    settings = {
       mail_smtpmode = "sendmail";
       mail_sendmailmode = "pipe";
       mail_from_address = "noreply";
       mail_domain = domain;

       enabledPreviewProviders = [
         #"OC\\Preview\\BMP"
         #"OC\\Preview\\GIF"
         "OC\\Preview\\JPEG"
         #"OC\\Preview\\Krita"
         "OC\\Preview\\MarkDown"
         #"OC\\Preview\\MP3"
         #"OC\\Preview\\OpenDocument"
         "OC\\Preview\\PNG"
         "OC\\Preview\\TXT"
         #"OC\\Preview\\XBitmap"
         "OC\\Preview\\HEIC"
       ];
       trusted_proxies = [ reverse_proxy_ip ];
       overwritehost = hostName;
       #trusted_domains = [ hostName ];
       maintenance_window_start = 2;  # 2 am, UTC
       default_phone_region = "DE";
    };

    extraAppsEnable = true;
    extraApps = {
      inherit (config.services.nextcloud.package.packages.apps)
        #news
        contacts calendar tasks
        forms
        groupfolders
        #memories  # photos  -> too many errors in log
        polls
        #whiteboard  # -> needs an additional server
        #unroundedcorners
        quota_warning
        #onlyoffice  # -> needs an additional server
        end_to_end_encryption
        ;

      #NOTE We can put the files here to test the app without using nixos-rebuild:
      #     /var/lib/nixos-containers/omas/var/lib/nextcloud/store-apps/calendarcustomcss
      #calendarcustomcss = ./nextcloud_calendarcustomcss;
      calendarcustomcss = (pkgs.fetchNextcloudApp {
        url = "calendarcustomcss";
        license = "agpl3Plus";
      }).overrideAttrs (_: {
        src = ./nextcloud_calendarcustomcss;
      });
    };

    # Admin interface was complaining about too small cache.
    phpOptions."opcache.interned_strings_buffer" = "23";
    # Admin interface was complaining about not enough memory.
    phpOptions.memory_limit = lib.mkForce "512M";  # default is equal to max upload file size

    phpOptions."session.upload_progress.enabled" = "0";
  };

  systemd.services."nextcloud-setup" = {
    after = [ "postgresql.service" ];
  };

  systemd.services."phpfpm-nextcloud" = {
    path = with pkgs; [ exiftool ];
  };

  services.phpfpm.pools.nextcloud.phpOptions = config.services.phpfpm.ourDefaultPhpOptions;
}
