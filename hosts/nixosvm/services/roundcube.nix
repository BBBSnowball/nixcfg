{ pkgs, config, privateForHost, ... }:
let
  baseDomain = privateForHost.sonline0.infoDomain;
  domain     = "webmail.${baseDomain}";
  mailDomain = "mail.${baseDomain}";
in
{
  services.roundcube = {
    enable = true;
    hostName = domain;

    package = pkgs.roundcube.withPlugins (plugins: [
      plugins.persistent_login
      #plugins.carddav
    ]);

    plugins = [
      "archive" "zipdownload" "password" "managesieve" "jqueryui" "persistent_login"
      #"html5_notifier"  # not available in nixpkgs, not needed
      #"carddav"         # not needed, would need additional config
    ];

    dicts = with pkgs.aspellDicts; [ en fr de es ];

    extraConfig = ''
      $config['imap_host'] = 'ssl://${mailDomain}:993';
      $config['smtp_host'] = 'tls://${mailDomain}';

      // mostly copied from mailinabox
      $config['skin'] = 'elastic';
      $config['login_autocomplete'] = 2;
      $config['login_username_filter'] = 'email';
      $config['password_charset'] = 'UTF-8';
      $config['junk_mbox'] = 'Spam';
      /* prevent CSRF, requires php 7.3+ */
      $config['session_samesite'] = 'Strict';
      $config['quota_zero_as_unlimited'] = true;
    '';
  };

  networking.firewall.allowedPorts.webmail = 8209;

  services.nginx.virtualHosts.${domain} = {
    forceSSL = false;
    enableACME = false;

    listen = [
      { addr = "0.0.0.0"; port = config.networking.firewall.allowedPorts.webmail.port; }
    ];
  };

  services.phpfpm.pools.roundcube.phpOptions = config.services.phpfpm.ourDefaultPhpOptions;
}
