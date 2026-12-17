#!/usr/bin/env bash
# macOS-specific aliases

# Keep OS upgrades and global npm updates explicit.
alias update='make -C "$DOT_FOLDER" update'

if [[ -d "/Applications/Google Chrome.app" ]]; then alias chrome='open -a "Google Chrome"'; fi
if [[ -d "/Applications/Google Chrome Canary.app" ]]; then alias canary='open -a "Google Chrome Canary"'; fi

# Flush Directory Service cache
alias flush="sudo dscacheutil -flushcache && sudo killall -HUP mDNSResponder"

# Clean up LaunchServices to remove duplicates in the "Open With" menu
alias lscleanup="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -kill -r -domain local -domain system -domain user && killall Finder"

# JavaScriptCore REPL
jscbin="/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Resources/jsc";
[ -e "${jscbin}" ] && alias jsc="${jscbin}";
unset jscbin;

# Trim new lines and copy to clipboard
alias c="tr -d '\n' | pbcopy"

# Empty Finder Trash
alias emptytrash="osascript -e 'tell application \"Finder\" to empty trash'"

# Show/hide hidden files in Finder
alias show="defaults write com.apple.finder AppleShowAllFiles -bool true && killall Finder"
alias hide="defaults write com.apple.finder AppleShowAllFiles -bool false && killall Finder"

# Hide/show all desktop icons (useful when presenting)
alias hidedesktop="defaults write com.apple.finder CreateDesktop -bool false && killall Finder"
alias showdesktop="defaults write com.apple.finder CreateDesktop -bool true && killall Finder"

# Disable/Enable Spotlight
alias spotoff="sudo mdutil -a -i off"
alias spoton="sudo mdutil -a -i on"

# PlistBuddy alias
alias plistbuddy="/usr/libexec/PlistBuddy"

# The old private airport utility is unavailable on newer macOS releases.
if command -v wdutil >/dev/null; then alias wifiinfo='sudo wdutil info'; fi

# Volume control
alias stfu="osascript -e 'set volume output muted true'"
alias pumpitup="osascript -e 'set volume output volume 100'"

# Kill all the tabs in Chrome to free up memory
alias chromekill="command ps ux | grep '[C]hrome Helper --type=renderer' | grep -v extension-process | tr -s ' ' | cut -d ' ' -f2 | xargs kill"

# Send the macOS lock shortcut. Requires Accessibility permission.
alias afk="osascript -e 'tell application \"System Events\" to keystroke \"q\" using {control down, command down}'"

if [[ -x "/Applications/Sublime Text.app/Contents/SharedSupport/bin/subl" ]]; then
    alias subl='/Applications/Sublime\ Text.app/Contents/SharedSupport/bin/subl'
fi
if command -v code >/dev/null; then
    alias vsc=code
elif [[ -x "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" ]]; then
    alias vsc='/Applications/Visual\ Studio\ Code.app/Contents/Resources/app/bin/code'
fi
