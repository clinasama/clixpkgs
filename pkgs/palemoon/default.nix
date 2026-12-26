{
  lib,
  stdenv,
  fetchurl,
  alsa-lib,
  autoPatchelfHook,
  copyDesktopItems,
  dbus-glib,
  ffmpeg_6,
  gtk3,
  libglvnd,
  libpulseaudio,
  libxt,
  makeDesktopItem,
  wrapGAppsHook3,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "palemoon";
  version = "35.1.1";

  src = fetchurl {
    url = "https://ftp2.palemoon.org/avx/linux/palemoon-${finalAttrs.version}.linux-x86_64-sse2_gtk3.tar.xz";
    hash = "sha256-mL7vmnr8MDX7K+r1Zr9vnej+ItzBDDnmR2liGzDO6M0=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    wrapGAppsHook3
  ];

  buildInputs = [
    alsa-lib
    dbus-glib
    gtk3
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
      name = "palemoon";
      desktopName = "Pale Moon Web Browser";
      comment = "Browse the World Wide Web";
      keywords = [
        "Internet"
        "WWW"
        "Browser"
        "Web"
        "Explorer"
      ];
      exec = "palemoon %u";
      terminal = false;
      type = "Application";
      icon = "palemoon";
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
      startupWMClass = "Pale moon";
      actions = {
        "NewTab" = {
          name = "Open new tab";
          exec = "palemoon -new-tab https://start.palemoon.org";
        };
        "NewWindow" = {
          name = "Open new window";
          exec = "palemoon -new-window";
        };
        "NewPrivateWindow" = {
          name = "Open new private window";
          exec = "palemoon -private-window";
        };
        "ProfileManager" = {
          name = "Open the Profile Manager";
          exec = "palemoon --ProfileManager";
        };
      };
    })
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/{bin,lib/palemoon}
    cp -R * $out/lib/palemoon/

    ln -s $out/{lib/palemoon,bin}/palemoon

    for iconpath in chrome/icons/default/default{16,32,48} icons/mozicon128; do
      n=''${iconpath//[^0-9]/}
      size=$n"x"$n
      mkdir -p $out/share/icons/hicolor/$size/apps
      ln -s $out/lib/palemoon/browser/"$iconpath".png $out/share/icons/hicolor/$size/apps/palemoon.png
    done

    # Disable the built-in updater, since the Nix store is read-only.
    install -Dm644 ${./zz-disableUpdates.js} $out/lib/palemoon/browser/defaults/preferences/zz-disableUpdates.js

    runHook postInstall
  '';

  dontWrapGApps = true;

  preFixup = ''
    # Make optional runtime dependencies available.
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          ffmpeg_6
          libglvnd
          libpulseaudio
        ]
      }"
    )
    wrapGApp $out/lib/palemoon/palemoon
  '';

  meta = {
    homepage = "https://www.palemoon.org/";
    description = "Open Source, Goanna-based web browser focusing on efficiency and customization";
    longDescription = ''
      Pale Moon is an Open Source, Goanna-based web browser focusing on
      efficiency and customization.

      Pale Moon offers you a browsing experience in a browser completely built
      from its own, independently developed source that has been forked off from
      Firefox/Mozilla code a number of years ago, with carefully selected
      features and optimizations to improve the browser's stability and user
      experience, while offering full customization and a growing collection of
      extensions and themes to make the browser truly your own.
    '';
    changelog = "https://repo.palemoon.org/MoonchildProductions/Pale-Moon/releases/tag/${finalAttrs.version}_Release";
    license = [
      lib.licenses.mpl20
      {
        fullName = "Pale Moon Redistribution License";
        url = "https://www.palemoon.org/redist.shtml";
        free = false;
      }
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "palemoon";
    platforms = [ "x86_64-linux" ];
  };
})
