# Root shells read a second generated config so the prompt character reflects
# the effective uid.
if (( EUID == 0 )); then
    export STARSHIP_CONFIG=@rootConfigPath@
fi

# starship renders username and hostname as separate modules. Publish the
# combined form so a remote session reads as one segment.
if [[ -n ${SSH_CONNECTION-}${SSH_CLIENT-}${SSH_TTY-} ]]; then
    export STARSHIP_SSH_IDENTITY="${USER}@${HOST%%.*}"
fi
