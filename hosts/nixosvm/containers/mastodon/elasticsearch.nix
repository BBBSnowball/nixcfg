# This software really isn't so nice:
# - Unfree license is annoying.
# - Version in nixpkgs is quite old.
# - We are supposed to use elasticsearch-setup-passwords
#   to change all the default passwords (ouch!).
#   - It doesn't seem to have any batch mode in the version that is in
#     the version that is in nixpkgs.
#   - We have to set $ES_HOME and create some symlinks in $ES_HOME/bin
#     to make it work, at all.
# - The NixOS module adds a script that waits for the daemon to respond
#   to HTTP requests and that script doesn't work with authorization.
#
# Well, here are the manual steps:
# - ES_HOME=/var/lib/elasticsearch ES_JAVA_HOME=/nix/store/fpfsb0fip56sdiphcfjdym87izgyf82d-openjdk-headless-11.0.29+7 elasticsearch-setup-passwords auto
# - Write down the passwords.
# - Create the role and user, see https://docs.joinmastodon.org/admin/elasticsearch/#security
# - Write password into secret file elasticsearch-pw-for-mastodon.
# - Restart container.
# - Fill Elasticsearch: `mastodon-tootctl search deploy`
{ lib, pkgs, ports, nixpkgs-elasticsearch, ... }:
let
  inherit (pkgs.stdenv.hostPlatform) system;
  #pkgsOld = nixpkgs-elasticsearch.legacyPackages.${system};
  pkgsOld = import nixpkgs-elasticsearch { inherit system; config.allowUnfree = true; };
in
{
  services.elasticsearch = {
    enable = true;
    port = ports.elasticsearch.port;
    tcp_port = ports.elasticsearch-internal.port;
    single_node = true;
    extraConf = ''
      xpack.security.enabled: true
      #discovery.type: single-node  # already set by NixOS module
    '' + lib.optionalString false ''
      # temporarily set this to false to fix this error:
      #   org.elasticsearch.ElasticsearchException: not all primary shards of [.geoip_databases] index are active
      # https://secognition.com/?p=1517
      #ingest.geoip.downloader.enabled: false
    '';

    # Elasticsearch is broken with newer nixpkgs. We pin it to the commit (in 25.11) that was working for us.
    # The version of Elasticsearch is the same but there are other changes that cause a segfault. More info:
    # https://github.com/NixOS/nixpkgs/issues/526834
    package = pkgsOld.elasticsearch;
  };

  nixpkgs.allowUnfreeByName = [
    "elasticsearch"
  ];

  # The post-startup script just waits for the instance to respond to
  # HTTP requests but that won't work without authentication.
  systemd.services.elasticsearch.postStart = lib.mkForce "";
}
