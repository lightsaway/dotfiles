#!/usr/bin/env bash
set -euo pipefail
action=$1
target=$2
context=$(docker context show)
endpoint=$(docker context inspect "$context" --format '{{.Endpoints.docker.Host}}')
if [[ $endpoint != unix:///* || -n ${DOCKER_HOST:-} || -n ${BUILDX_BUILDER:-} ]]; then
  echo 'Refusing remote or overridden Docker connections' >&2
  exit 2
fi
docker_cmd=(docker --context "$context")
echo "Docker context: $context ($endpoint)"
case "$target" in
  docker)
    builder=$("${docker_cmd[@]}" buildx inspect --builder "$context")
    driver=$(awk '$1 == "Driver:" {print $2}' <<<"$builder")
    node=$(awk '$1 == "Endpoint:" {print $2}' <<<"$builder")
    if [[ $driver != docker || $node != "$context" ]]; then
      echo 'Expected the local Docker engine builder for this context' >&2
      exit 2
    fi
    cmd=("${docker_cmd[@]}" buildx prune --builder "$context" --filter until=168h --force)
    if [[ $action == preview ]]; then "${docker_cmd[@]}" system df; fi
    ;;
  docker-images)
    cmd=("${docker_cmd[@]}" image prune --filter until=168h --force)
    if [[ $action == preview ]]; then
      echo 'All dangling images shown below. Only images older than seven days are eligible.'
      "${docker_cmd[@]}" image ls --filter dangling=true
    fi
    ;;
  *) exit 2 ;;
esac
printf 'Command:'
printf ' %q' "${cmd[@]}"
printf '\n'
case "$action" in
  apply) "${cmd[@]}" ;;
  preview) echo "Preview only. Run cache $target --apply to execute." ;;
  *) exit 2 ;;
esac
