{ config, lib, pkgs, modules, privateForHost, secretForHost, mainFlake, ... }:
let
  ports = config.networking.firewall.allowedPorts;
  name = "janina-komm";
  containerName = "${name}-wordpress";
  inherit (privateForHost.janina) url3 url4 smtpHost;
  urls = [ url3 url4 ];
  mainUrl = lib.elemAt urls 0;
  domain = mainUrl;
in {
  containers.${containerName} = {
    autoStart = true;
    config = { config, pkgs, ... }: let
      #path = config.services.httpd.virtualHosts.${name}.documentRoot;
      path = config.services.nginx.virtualHosts.${name}.root;
      wp-cmd = pkgs.writeShellScriptBin "wp-${name}" ''
        exec sudo -u wordpress -- ${pkgs.wp-cli}/bin/wp --path=${path} "$@"
      '';
    in {
      imports = [
        mainFlake.nixosModules.sendmail
        modules.container-common
        ./parts/wordpress-pkgs.nix
      ];

      environment.systemPackages = with pkgs; [
        wp-cmd unzip
      ];

      services.wordpress.webserver = "nginx";

      services.wordpress.sites.${name} = {
        database = {
          socket = "/run/mysqld/mysqld.sock";
          name = "wordpress";
          createLocally = true;
        };
        extraConfig = ''
          if (strpos($_SERVER['HTTP_X_FORWARDED_PROTO'], 'https') !== false)
            $_SERVER['HTTPS']='on';
        '';
        themes = {
          inherit (pkgs.myWordpressThemes)
            oceanwp neve ashe twentyseventeen;
          #inherit (pkgs.wordpressPackages) twentyseventeen;
        };
        plugins = {
          inherit (pkgs.wordpressPackages.plugins)
            cookie-notice
            wp-gdpr-compliance
            wpforms-lite
            #wp-mail-smtp
            wp-change-email-sender;
          inherit (pkgs.myWordpressPlugins)
            #ultimate-addons-for-gutenberg
            elementor
            ;
        };
        virtualHost = {
          adminAddr = "postmaster@${mainUrl}";
          serverAliases = urls;
          listen = [ { port = ports."${name}-wordpress".port; } ];
          locations."/extra-fonts" = {
            #alias = "/var/www/extra-fonts";
            alias = "/var/www%{REQUEST_URI}";  # oh, well... ugly hack!
            extraConfig = ''
              Require all granted
            '';
          };
        };
      };

      services.mysql.settings.mysqld.skip-networking = true;

      programs.sendmail-to-smarthost = {
        enable = true;
        inherit smtpHost;
        sender = "noreply@${mainUrl}";
        passwordFile = "/run/credentials/system/smtp-password";
      };

      systemd.services.nginx.serviceConfig.LoadCredential = [
        "wordpress-passwd:/run/credentials/system/wordpress-passwd"
      ];

      services.nginx.virtualHosts."${name}" = let
        phpConfig = config.services.nginx.virtualHosts."${name}".locations."~ \\.php$".extraConfig;
        #phpConfig = "";  #FIXME

        protectLocation = {
          basicAuthFile = "/run/credentials/nginx.service/wordpress-passwd";
        };
      in {
        listen = [ {
          addr = "0.0.0.0";
          port = ports."${name}-wordpress".port;
        } ];

        serverAliases = urls;

        locations."/admin".extraConfig = ''rewrite ^/(.*)$ http://${domain}/wp-admin/ redirect;'';
        locations."/admin/".extraConfig = ''rewrite ^/(.*)$ http://${domain}/wp-admin/ redirect;'';
        locations."/wp-admin/" = { extraConfig = "add_header X-Debug 2;"; } // protectLocation;
        locations."= /wp-login.php" = { extraConfig = phpConfig + "add_header X-Debug 3;"; } // protectLocation;
        # We need higher priority than the *.php regex.
        locations."~ ^/wp-admin/.*\\.php$" = {
          priority = 490;
          extraConfig = phpConfig + "add_header X-Debug 4;";
        } // protectLocation;
      };
    };

    bindMounts."/run/credentials/system".hostPath = "/run/credentials/container@${containerName}.service";
  };

  systemd.services."container@${containerName}".serviceConfig.LoadCredential = [
    "smtp-password:${secretForHost}/smtp-password.txt"
    "wordpress-passwd:${secretForHost}/janina-wordpress-passwd"
  ];

  networking.firewall.allowedPorts."${name}-wordpress" = 8087;
}
