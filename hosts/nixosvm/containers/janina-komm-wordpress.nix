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
        mainFlake.nixosModules.php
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

          # avoid warning because Wordpress cannot update itself (obviously)
          define('WPMU_PLUGIN_DIR', '${pkgs.writeTextFile {
            name = "wordpress-must-use";
            destination = "/disable-site-status-tests.php";
            # see https://plugins.trac.wordpress.org/browser/disable-wordpress-updates/trunk/disable-updates.php
            # and https://developer.wordpress.org/reference/hooks/site_status_tests/#comment-3216
            # and https://stackoverflow.com/questions/21449197/wordpress-configuration-via-add-filter/35202129#35202129
            # and /nix/store/j49216mc1i89.../share/wordpress/wp-admin/includes/class-wp-site-health.php
            text = ''
              <?php
              function remove_background_updates_test($tests) {
                unset( $tests['async']['background_updates'] );
                unset( $tests['direct']['plugin_theme_auto_updates'] );
                unset( $tests['direct']['update_temp_backup_writable'] );
                return $tests;
              }
              add_filter( 'site_status_tests', 'remove_background_updates_test' );
              ?>
            '';
          }}');

          # Astra theme tries to access filesystem "for managing local doc files" and this page will fail
          # with an internal error when it tries to do so with FTP: /wp-admin/admin.php?page=astra
          define('FS_METHOD', 'direct');
          # Let's tell Wordpress that it cannot write to the filesystem because Nix store is readonly anyway.
          define( 'DISALLOW_FILE_MODS', true );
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

      services.phpfpm.pools."wordpress-${name}".phpOptions = config.services.phpfpm.ourDefaultPhpOptions;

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

        # admin-ajax.php is used for contact form, so must be accessible without login.
        locations."~ ^/wp-admin/admin-ajax\\.php$" = {
          priority = 480;
          extraConfig = phpConfig + "add_header X-Debug 5;";
        };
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
