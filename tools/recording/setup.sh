set -eu
dir=$(cat workspace-root)
export dir
export DOCKER_HOST=$(docker context inspect --format '{{.Endpoints.docker.Host}}')
export OPAMROOT="$(cat "$lab/emptyIntel7a.prefix")/home/.opam" OPAMSWITCH=5.4.0+ox
export HOME="$dir" ZDOTDIR="$dir"
export PATH="$OPAMROOT/5.4.0+ox/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
unset RATTLE ANTT ANTT_CORE ANTT_CONTAINER ANTT_SSH VOX_ANTT_IMAGE VOX_OUT PYTHONPATH LEANOX_CACHE
export TMPDIR="$dir/tmp/"
