{ pkgs, ... }:
{
  home.packages = with pkgs; [ xclip wl-clipboard xdg-utils ];
  home.sessionPath = [ "/snap/bin" ];
}
