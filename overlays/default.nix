final: prev:
let
    azureCli = import ./azure-cli final prev;
    bottom = import ./bottom final prev;
    dotnetTools = import ./dotnet-tools final prev;
    fonts = import ./fonts final prev;
    ghostty = import ./ghostty final prev;
    graphify = import ./graphify final prev;
    pamU2f = import ./pam-u2f final prev;
    pi = import ./pi final prev;
    pinentryQuickshell = import ./pinentry-quickshell final prev;
    rofi = import ./rofi final prev;
    yubikeyTouchDetector = import ./yubikey-touch-detector final prev;
in
azureCli
// bottom
// dotnetTools
// fonts
// ghostty
// graphify
// pamU2f
// pi
// pinentryQuickshell
// rofi
// yubikeyTouchDetector
