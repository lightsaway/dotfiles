# Prefer the distribution's guarded loader. Homebrew's v2 loader checks Bash >= 4.2.
[[ -z ${BASH_COMPLETION_VERSINFO:-} ]] || return 0
for _completion in "${HOMEBREW_PREFIX:-/nonexistent}/etc/profile.d/bash_completion.sh" \
                   "${HOMEBREW_PREFIX:-/nonexistent}/etc/bash_completion" \
                   /etc/profile.d/bash_completion.sh /etc/bash_completion; do
    if [[ -r "$_completion" ]]; then
        source "$_completion"
        break
    fi
done
unset _completion
