{ pkgs, ... }:
let
  # Isolated profile directory ensures it launches in a dedicated process
  # with its own cookies/login state and proper Wayland app_id,
  # even when your main Chrome browser is already open.
  solvedexile = pkgs.writeShellScriptBin "solvedexile" ''
    exec ${pkgs.google-chrome}/bin/google-chrome-stable \
      --user-data-dir="$HOME/.local/share/webapps/solvedexile" \
      --class="solvedexile" \
      --no-first-run \
      --no-default-browser-check \
      --app="https://app.solvedexile.com/" "$@"
  '';

  solvedexile-desktop = pkgs.makeDesktopItem {
    name = "solvedexile";
    desktopName = "Solved Exile";
    comment = "Solved Exile PoE Build Tool";
    exec = "${solvedexile}/bin/solvedexile";
    icon = "web-browser"; # Or point to a local PNG path, e.g. "/home/omni/.local/share/icons/solvedexile.png"
    terminal = false;
    categories = [ "Game" "Utility" ];
    startupWMClass = "solvedexile";
  };
in {
  environment.systemPackages = [
    solvedexile
    solvedexile-desktop
  ];
}
