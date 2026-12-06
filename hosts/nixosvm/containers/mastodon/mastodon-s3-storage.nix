# see https://docs.joinmastodon.org/admin/optional/object-storage/
#
# We would like to have cache on S3 and local media in local files,
# but that doesn't seem to be an option with current Mastodon.

# Can we use S3_KEY_PREFIX as an additional bit of security?
# No, because Mastodon doesn't provide any way to set the option
# :s3_prefixes_in_alias for Paperclip.
# (and default error reply from Scaleway would leak the prefix
# because it isn't supposed to be secret)

# Scaleway:
# - change organization settings to allow long-lived access keys
# - create project
# - create application "Mastodon"
# - create policy and apply it to the application:
#   - Permission sets: ObjectStorageObjectsRead, ObjectStorageObjectsWrite, ObjectStorageObjectsDelete
#   - set scope to the project
# - create access key for the application
#   - Check expiration after creating it. The web UI often switches to the current day when we click the generate button.
# - create bucket
# - apply bucket policy (see secrets dir)

{ lib, config, domain, ports, ... }:
let
  bucketPrefix = builtins.replaceStrings ["."] ["-"] domain;
  bucketName = "${bucketPrefix}-data";

  webDomain = config.services.mastodon.extraConfig.WEB_DOMAIN;
  mediaDomain = "f42.${domain}";

  cacheDirectoryReal = "/var/cache/dedicated/nginx-f42";
  cacheDirectory = "/var/cache/nginx/f42";

  # We have to set a resolver here and we don't want to use any dynamic IPs here.
  # We were using Quad9 but they are unable to serve France at the moment due to a court ruling.
  # see https://uptime.quad9.net/maintenance/1131466?mp=true
  # We are using FFMUC's resolver, for now.
  # see https://dns-setup.ffmuc.net/
  # We don't have any reason to apply this fix for hosts outside of France.
  #resolver = "9.9.9.9";
  resolver = "5.1.66.255 185.150.99.255";
in
{
  config = {
    services.mastodon = {
      extraConfig = {
        S3_ENABLED = "true";

        S3_BUCKET = "${bucketPrefix}-data";

        # one zone is enough and we want to avoid cost for inter-zone transfer
        S3_STORAGE_CLASS = "ONEZONE_IA";

        # default is public-read but we assign permissions by policy
        S3_PERMISSION = "private";

        # Scaleway in Paris
        S3_ENDPOINT = "https://s3.fr-par.scw.cloud";

        # Could we use "${webDomain}/s3"? Probably. A seperate origin for media is probably a good idea,
        # so let's stick with the example in the Mastodon documentation.
        S3_ALIAS_HOST = mediaDomain;

        # We regularly get 'Storage server error: Net::ReadTimeout' for some reason. Maybe this helps.
        S3_READ_TIMEOUT = "20";
      };

      extraEnvFiles = [
        # contains: AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, S3_KEY_PREFIX
        "/run/credstore/secret_mastodon-s3-env"
      ];
    };

    # see https://docs.joinmastodon.org/admin/optional/object-storage-proxy/
    services.nginx.virtualHosts."${mediaDomain}" = {
      forceSSL = false;
      enableACME = false;

      listen = [
        { addr = "0.0.0.0"; port = ports.mastodon-media.port; }
      ];

      # from Mastodon documentation:
      # "We are using $s3_backend as a variable to force nginx to perform a DNS resolution on its value [...]"
      extraConfig = ''
        set $s3_backend 'https://${bucketName}.s3.fr-par.scw.cloud';
        # defines $s3_referer
        set $s3_referer 'dummy';
        include /run/credentials/nginx.service/secret_mastodon-s3-referer.conf;


        keepalive_timeout 30;
      '';

      locations."= /".return = "303 https://${webDomain}/";
      #locations."= /favicon.ico".return = "303 https://${webDomain}/favicon.ico";  # we don't have any .ico for this

      locations."/" = {
        tryFiles = "$uri @s3";

        extraConfig = ''
          # files that are served by the fallback should also get the cache headers
          expires 1y;
          add_header Cache-Control public;
          add_header 'Access-Control-Allow-Origin' '*';
          add_header X-Cache-Status 'LOCAL';
          add_header X-Content-Type-Options nosniff;
          add_header Content-Security-Policy "default-src 'none'; form-action 'none'";
        '';
      };

      # fallback to local files
      root = "/var/lib/mastodon/public-system/";
      locations."/system/".alias = "/var/lib/mastodon/public-system/";
      #locations."/cache/".alias = "/var/lib/mastodon/public-system/cache/";

      locations."@s3" = {
        #proxyPass = "$s3_backend$uri";  # linter doesn't accept this
        proxyPass = "$s3_backend";

        recommendedProxySettings = false;  # not useful here (e.g. X-Real-IP)

        extraConfig = ''
          limit_except GET {
            deny all;
          }

          resolver ${resolver};
          proxy_set_header Connection ''';
          proxy_set_header Authorization ''';
          proxy_set_header Referer $s3_referer;  # added by us
          proxy_hide_header Set-Cookie;
          proxy_hide_header 'Access-Control-Allow-Origin';
          proxy_hide_header 'Access-Control-Allow-Methods';
          proxy_hide_header 'Access-Control-Allow-Headers';
          proxy_hide_header x-amz-id-2;
          proxy_hide_header x-amz-request-id;
          proxy_hide_header x-amz-storage-class;  # added by us
          proxy_hide_header x-amz-meta-server-side-encryption;
          proxy_hide_header x-amz-server-side-encryption;
          proxy_hide_header x-amz-bucket-region;
          proxy_hide_header x-amzn-requestid;
          proxy_ignore_headers Set-Cookie;
          proxy_intercept_errors off;

          proxy_cache CACHE;
          proxy_cache_valid 200 48h;
          proxy_cache_use_stale error timeout updating http_500 http_502 http_503 http_504;
          proxy_cache_lock on;
          proxy_cache_revalidate on;  # added by us

          expires 1y;
          add_header Cache-Control public;
          add_header 'Access-Control-Allow-Origin' '*';
          add_header X-Cache-Status $upstream_cache_status;
          add_header X-Content-Type-Options nosniff;
          add_header Content-Security-Policy "default-src 'none'; form-action 'none'";
        '';
      };
    };

    systemd.services.nginx.serviceConfig.LoadCredential = "secret_mastodon-s3-referer.conf";

    systemd.tmpfiles.rules = [
      "d ${cacheDirectory} 0700 nginx nginx"
    ];

    #services.nginx.appendHttpConfig = ''
    #  proxy_cache_path ${cacheDirectory} keys_zone=CACHE:10m max_size=5G min_free=1G;
    #'';
    services.nginx.proxyCachePath.f42 = {
      enable = true;
      keysZoneName = "CACHE";
      maxSize = "5g min_free=1g";
    };

    # add bind mount below /var/cache/nginx because other paths won't be available in the service
    fileSystems.${cacheDirectory} = {
      depends = [ "/var/cache/dedicated" ];
      device = cacheDirectoryReal;
      fsType = "none";
      options = [ "bind" ];
    };
  };
}
