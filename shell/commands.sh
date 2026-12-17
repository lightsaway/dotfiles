# Expose a short interactive name without replacing Graphviz's executable.
dot() {
  case "${1:-help}" in
    aliases)
      alias
      git -C "$DOT_FOLDER" aliases
      ;;
    doctor)
      local result=0
      command bash "$DOT_FOLDER/scripts/dot.sh" "$@" || result=$?
      if [[ $# == 1 ]]; then
        (source "$DOT_FOLDER/shell/shortcuts.sh") || result=1
      fi
      return "$result"
      ;;
    help | status | versions | check | drift | cache | benchmark | outdated | update | backup | restore | health | report | history | schedule)
      command bash "$DOT_FOLDER/scripts/dot.sh" "$@"
      ;;
    *)
      if (
        unset -f dot
        command -v dot >/dev/null
      ); then
        command dot "$@"
      else
        command bash "$DOT_FOLDER/scripts/dot.sh" "$@"
      fi
      ;;
  esac
}
_dotfiles_complete() {
  local choices=(help status doctor versions aliases check drift cache benchmark outdated update backup restore health report history schedule)
  local targets=(status all --apply uv-prune uv npm bun-prune bun pnpm yarn yarn-mac go go-mod cargo docker docker-images playwright xcode zig)
  if [[ -n ${ZSH_VERSION:-} ]]; then
    if [[ $CURRENT == 2 ]]; then
      compadd -- "${choices[@]}"
    elif [[ ${words[2]} == cache && $CURRENT == 3 ]]; then
      compadd -- "${targets[@]}"
    elif [[ ${words[2]} == cache && $CURRENT == 4 ]]; then
      compadd -- --apply
    elif [[ ${words[2]} == report && $CURRENT == 3 ]]; then
      compadd -- --diff --full
    elif [[ ${words[2]} == health && $CURRENT == 3 ]]; then
      compadd -- --quiet --full
    elif [[ ${words[2]} == restore ]]; then _files -g '*.age'; fi
  else
    if [[ $COMP_CWORD == 2 && ${COMP_WORDS[1]} == cache ]]; then
      choices=("${targets[@]}")
    elif [[ $COMP_CWORD == 3 && ${COMP_WORDS[1]} == cache ]]; then
      choices=(--apply)
    elif [[ $COMP_CWORD == 2 && ${COMP_WORDS[1]} == report ]]; then
      choices=(--diff --full)
    elif [[ $COMP_CWORD == 2 && ${COMP_WORDS[1]} == health ]]; then
      choices=(--quiet --full)
    elif [[ $COMP_CWORD != 1 ]]; then return 0; fi
    COMPREPLY=($(compgen -W "${choices[*]}" -- "${COMP_WORDS[COMP_CWORD]}"))
  fi
}
if [[ -n ${ZSH_VERSION:-} ]]; then
  if command -v compdef >/dev/null; then compdef _dotfiles_complete dot dotfiles; fi
else
  complete -F _dotfiles_complete dot dotfiles
fi
