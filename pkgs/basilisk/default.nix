{
  lib,
  stdenv,
  fetchurl,
  alsa-lib,
  autoPatchelfHook,
  copyDesktopItems,
  dbus,
  ffmpeg,
  gtk3,
  libglvnd,
  libpulseaudio,
  libXcomposite,
  libXdamage,
  libXfixes,
  libxt,
  makeDesktopItem,
  wrapGAppsHook3,
}:

let
  release = "2026.12.20";
  buildId = "20261219005254";
in
stdenv.mkDerivation {
  pname = "basilisk";
  version = release;

  src = fetchurl {
    url = "https://dl.basilisk-browser.org/basilisk-${buildId}.linux-x86_64-gtk3.tar.xz";
    hash = "sha256-mtxUO/mpuF9faNotuCLnh1QZWh/QCeOaI1DZYtSidr8=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    wrapGAppsHook3
  ];

  buildInputs = [
    alsa-lib
    (lib.getLib dbus)
    gtk3
    libXcomposite
    libXdamage
    libXfixes
    libxt
    (lib.getLib stdenv.cc.cc)
  ];

  # The archive ships a legacy GTK2 fallback library that is not used by the
  # GTK3 build. GTK2 has been removed from nixpkgs, so skip its missing deps.
  autoPatchelfIgnoreMissingDeps = [
    "libgtk-x11-2.0.so.0"
    "libgdk-x11-2.0.so.0"
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "basilisk";
      desktopName = "Basilisk Web Browser";
      comment = "Browse the World Wide Web";
      keywords = [
        "Internet"
        "WWW"
        "Browser"
        "Web"
        "Explorer"
      ];
      exec = "basilisk %u";
      terminal = false;
      type = "Application";
      icon = "basilisk";
      categories = [
        "Network"
        "WebBrowser"
      ];
      mimeTypes = [
        "text/html"
        "text/xml"
        "application/xhtml+xml"
        "application/xml"
        "application/rss+xml"
        "application/rdf+xml"
        "image/gif"
        "image/jpeg"
        "image/png"
        "x-scheme-handler/http"
        "x-scheme-handler/https"
        "x-scheme-handler/ftp"
        "x-scheme-handler/chrome"
        "video/webm"
        "application/x-xpinstall"
      ];
      startupNotify = true;
      startupWMClass = "Basilisk";
      actions = {
        "NewTab" = {
          name = "Open new tab";
          exec = "basilisk -new-tab https://start.basilisk-browser.org";
        };
        "NewWindow" = {
          name = "Open new window";
          exec = "basilisk -new-window";
        };
        "NewPrivateWindow" = {
          name = "Open new private window";
          exec = "basilisk -private-window";
        };
        "ProfileManager" = {
          name = "Open the Profile Manager";
          exec = "basilisk --ProfileManager";
        };
      };
    })
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/{bin,lib/basilisk}
    cp -R * $out/lib/basilisk/

    ln -s $out/{lib/basilisk,bin}/basilisk

    for iconpath in chrome/icons/default/default{16,32,48} icons/mozicon128; do
      n=''${iconpath//[^0-9]/}
      size=$n"x"$n
      mkdir -p $out/share/icons/hicolor/$size/apps
      ln -s $out/lib/basilisk/browser/"$iconpath".png $out/share/icons/hicolor/$size/apps/basilisk.png
    done

    # Disable the built-in updater, since the Nix store is read-only.
    install -Dm644 ${./zz-disableUpdates.js} $out/lib/basilisk/browser/defaults/preferences/zz-disableUpdates.js

    runHook postInstall
  '';

  dontWrapGApps = true;

  preFixup = ''
    # Make optional runtime dependencies available.
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          ffmpeg
          libglvnd
          libpulseaudio
        ]
      }"
    )
    wrapGApp $out/lib/basilisk/basilisk
  '';

  meta = {
    homepage = "https://basilisk-browser.org/";
    description = "Open source, XUL-based web browser focused on stability and customization";
    longDescription = ''
      Basilisk is an independently developed web browser built on the
      Unified XUL Platform (UXP), with roots in Firefox. It provides a
      traditional desktop interface, extensive customization, and support
      for classic XUL extensions and plugins.
    '';
    changelog = "https://basilisk-browser.org/releasenotes.html";
    license = lib.licenses.mpl20;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "basilisk";
    platforms = [ "x86_64-linux" ];
  };
}
