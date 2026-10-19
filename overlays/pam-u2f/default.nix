# Upstream pam_u2f asks for the touch before the PIN is checked, so a wrong
# PIN still shows the touch cue. The patch checks the PIN first and drops
# the "Please" wording from the PIN and touch prompts.
# Upstream: https://github.com/Yubico/pam-u2f (1.4.0)
final: prev: {
    pam_u2f = prev.pam_u2f.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./pin-before-cue.patch ];
    });
}
