{ lib, ... }:
with lib;
{
  options.services.phpfpm.ourDefaultPhpOptions = mkOption {
    type = types.lines;
    description = ''
      Options that we want to add to phpOptions of all pools.
      As there isn't any automatic way to do this, we must remember to manually add them.
    '';
  };

  # check all php.ini files with this command:
  # pgrep -f 'php-fpm: master process' | while read p ; do x="$(cat /proc/$p/cgroup)"; s="${x##*/}"; cmd="$(nsenter -m -t "$p" -- grep "^ExecStart=" /etc/systemd/system/"$s")"; i="${cmd##* -c }"; echo ""; echo "== $(cat /proc/$p/cmdline | tr -d \\0) =="; echo "$i:"; grep session.upload_progress.enabled "$i" ; done

  config.services.phpfpm.ourDefaultPhpOptions = mkDefault ''
    # defense-in-depth for CVE-2026-109619
    # see https://www.php.net/archive/2026.php#2026-10-23-1
    session.upload_progress.enabled=0
  '';
}
