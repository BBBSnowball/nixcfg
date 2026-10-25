{ pkgs, config, privateForHost, ... }:
let
  inherit (privateForHost.sonline0) infoDomain spaceDomain ipv4Net vms;
  ourIp = "${ipv4Net.prefix}${builtins.toString vms.nixosvm.number}";
  slave = "${ipv4Net.prefix}${builtins.toString vms.mailinabox.number}";
  localNet = "${ipv4Net.prefix}128/25";
in
{
  networking.firewall.allowedPorts.bind-dns = 8210;

  # We do not want to use bind as resolver for this VM.
  networking.resolvconf.useLocalResolver = false;

  environment.systemPackages = [ pkgs.bind ];

  services.bind = {
    enable = true;
    ipv4Only = true;
    listenOn = [ ourIp ];
    listenOnPort = config.networking.firewall.allowedPorts.bind-dns.port;

    zones."dyn.${spaceDomain}" = {
      master = true;
      file = "/etc/bind/zones/dyn.${spaceDomain}.txt";
      #slaves = [ ''${slave}; key "xfr-key"'' ];
    };

    # The generated config would be checked by named-checkconf, which won't find all the
    # keys and zonefiles that are not accessible in the Nix builder. Thus, we have to
    # write our own config file.
    configFile = let
      inherit (builtins) toString;
      cfg = config.services.bind;
    in pkgs.writeText "named.conf" ''
      include "/etc/bind/rndc.key";
      controls {
        inet 127.0.0.1 allow {localhost;} keys {"rndc-key";};
      };

      options {
        listen-on port ${toString cfg.listenOnPort} { 127.0.0.1; ${ourIp}; };
        directory "/run/named";
        // don't store generated keys under /run
        key-directory "/etc/bind/keys2";
        pid-file "/run/named/named.pid";
        forwarders {};
      };

      # generate with: tsig-keygen ddns-key
      include "/etc/bind/keys/xfr-key.key";
      include "/etc/bind/keys/ddns-key.key";

      acl localnet { 127.0.0.1; ${localNet}; };

      dnssec-policy "dyn-policy" {
        keys {
          ksk lifetime unlimited algorithm ecdsap256sha256;
          zsk lifetime 90d algorithm ecdsap256sha256;
        };
        signatures-refresh 3d;
        signatures-validity 14d;
        publish-safety 1d;
        retire-safety 1d;
        max-zone-ttl 1d;       # must be >= SOA record TTL for safe rollover
      };

      zone "hs.${spaceDomain}" {
        type master;
        file "/etc/bind/zones/hs.${spaceDomain}.txt";
        dnssec-policy "dyn-policy";
        inline-signing yes;
        allow-query { any; };
        allow-update { !{ !localnet; any; }; key "ddns-key"; };
        allow-transfer { !{ !localnet; any; }; key "xfr-key"; };
        also-notify { ${slave} key "xfr-key"; };
        notify explicit;
      };
    '';
  };

  environment.etc."bind/zones/hs.${spaceDomain}.txt".text = ''
    $TTL 3600	; 1 hour
    hs.${spaceDomain}.	IN SOA	ns1.mail.${infoDomain}. hostmaster.mail.${infoDomain}. (
    				10         ; serial
    				10800      ; refresh (3 hours)
    				3600       ; retry (1 hour)
    				604800     ; expire (1 week)
    				3600       ; minimum (1 hour)
    				)
    			NS	ns1.mail.${infoDomain}.
    			NS	ns2.mail.${infoDomain}.
    $TTL 300	; 5 minutes
    x.hs.${spaceDomain}.		A	1.2.3.5
    y.hs.${spaceDomain}.		A	1.1.1.10
                            TXT	"abc"
  '';

  #NOTE We have this config on mailinabox:
  #key:
  #  name: "xfr-key"
  #  algorithm: hmac-sha256
  #  secret: "..."
  #zone:
  #  name: "hs.$d"
  #  zonefile: "/etc/nsd/zones/hs.$d.txt"
  #  request-xfr: $ip@8210 xfr-key
  #  # We are not using $ip here because we see our public IP as the source, due to NAT rules, I assume.
  #  allow-notify: 0.0.0.0/0 xfr-key
  #
  #NOTE We have to add a DS record to the parent zone.
  #  rndc zonestatus hs.$spaceDomain
  #  ndc dnssec hs.$spaceDomain -status
  #  dig @127.0.0.1 -p 8210 hs.$spaceDomain DNSKEY
  #  dig @127.0.0.1 -p 8210 hs.$spaceDomain DNSKEY | grep 'DNSKEY\s*257' | dnssec-dsfromkey -f - hs.$spaceDomain.
  #
  # Verify by: delv x.hs.$spaceDomain +rtrace
}
