#! @bash@
@logger@ "DEBUG: call to @exe@: $*"
declare -a xs args
bwrap_args=(
  --ro-bind /nix /nix
  --ro-bind /etc /etc
  --tmpfs /run
  --proc /proc
  --unshare-all
  --new-session
  --die-with-parent
)
prev=""
for x in "$@" ; do
  case "$prev" in
    -i)  @logger@ "DEBUG: input:  $x"; bwrap_args+=(--ro-bind "$x" "$x") ;;
    -y)  @logger@ "DEBUG: output: $x"; bwrap_args+=(--bind "$x" "$x") ;;
  esac
  prev="$x"
done
#exec @ffmpeg@@exe@ "$@"
@logger@ "DEBUG: @bwrap@ ${bwrap_args[*]} -- @ffmpeg@@exe@ $*"
#@bwrap@ "${bwrap_args[@]}" -- @ffmpeg@@exe@ "$@"
@bwrap@ "${bwrap_args[@]}" -- @ffmpeg@@exe@ "$@" -loglevel error 2> >(logger -s --tag "DEBUG ffmpeg stderr")
x="$?"
@logger@ "DEBUG: exit code $x"
if [ "$x" != "0" ] ; then
  @logger@ "DEBUG: try again without bwrap"
  @ffmpeg@@exe@ "$@"
  x="$?"
  @logger@ "DEBUG: exit code $x"
fi
exit "$x"

