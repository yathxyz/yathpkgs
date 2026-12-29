{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  proton-ge-bin,
  bison,
  flex,
  pkg-config,
  gettext,
  perl,
  pkgsi686Linux,
  pkgsCross,
}: let
  inherit (proton-ge-bin) version;

  # Upstream Wine 10.0 release tarball — includes pre-generated configure,
  # config.h.in, and all build scaffolding. The font.c code is identical
  # to Valve's Wine 10.0 fork for the alloc_font_handle code path.
  wineSrc = fetchurl {
    url = "https://dl.winehq.org/wine/source/10.0/wine-10.0.tar.xz";
    hash = "sha256-xeCz9ffvr7MOnNTZxiS4XFgxcdM1SdkzzTQC80GsNgE=";
  };

  patch = ./font-handle-limit.patch;

  # Build only win32u for a given architecture
  mkWin32u = {
    name,
    buildStdenv,
    configureFlags ? [],
    mingwGcc,
  }:
    buildStdenv.mkDerivation {
      pname = "wine-win32u-${name}";
      inherit version;
      src = wineSrc;
      patches = [patch];

      nativeBuildInputs = [
        bison
        flex
        pkg-config
        gettext
        perl
        mingwGcc
      ];

      configureFlags =
        [
          "--without-alsa"
          "--without-capi"
          "--without-coreaudio"
          "--without-cups"
          "--without-dbus"
          "--without-gphoto"
          "--without-gssapi"
          "--without-gstreamer"
          "--without-inotify"
          "--without-krb5"
          "--without-netapi"
          "--without-opencl"
          "--without-opengl"
          "--without-osmesa"
          "--without-oss"
          "--without-pcap"
          "--without-pcsclite"
          "--without-pulse"
          "--without-sane"
          "--without-sdl"
          "--without-udev"
          "--without-unwind"
          "--without-usb"
          "--without-v4l2"
          "--without-freetype"
          "--without-fontconfig"
          "--without-vulkan"
          "--without-wayland"
          "--without-x"
          "--without-xcomposite"
          "--without-xcursor"
          "--without-xfixes"
          "--without-xinerama"
          "--without-xinput"
          "--without-xinput2"
          "--without-xrandr"
          "--without-xrender"
          "--without-xshape"
          "--without-xshm"
          "--without-xxf86vm"
          "--disable-tests"
        ]
        ++ configureFlags;

      enableParallelBuilding = true;

      installPhase = ''
        runHook preInstall
        mkdir -p $out
        cp dlls/win32u/win32u.so $out/ 2>/dev/null || true
        cp dlls/win32u/win32u.dll $out/ 2>/dev/null || true
        # Also check make install output
        make install DESTDIR=$TMPDIR/wine-install || true
        find $TMPDIR/wine-install -name "win32u.so" -exec cp {} $out/ \;
        find $TMPDIR/wine-install -name "win32u.dll" -exec cp {} $out/ \;
        ls -la $out/
        test -f $out/win32u.so || (echo "ERROR: win32u.so not found"; exit 1)
        test -f $out/win32u.dll || (echo "ERROR: win32u.dll not found"; exit 1)
        runHook postInstall
      '';

      dontFixup = true;
    };

  win32u-x86_64 = mkWin32u {
    name = "x86_64";
    buildStdenv = stdenv;
    configureFlags = ["--enable-win64"];
    mingwGcc = pkgsCross.mingwW64.buildPackages.gcc;
  };

  win32u-i386 = mkWin32u {
    name = "i386";
    buildStdenv = pkgsi686Linux.stdenv;
    configureFlags = [];
    mingwGcc = pkgsCross.mingw32.buildPackages.gcc;
  };

  protonSrc = proton-ge-bin.steamcompattool;
in
  stdenvNoCC.mkDerivation {
    pname = "proton-ge-patched";
    inherit version;

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    outputs = ["out" "steamcompattool"];

    installPhase = ''
      # $out is just a breadcrumb
      mkdir -p $out
      echo "Use the steamcompattool output. Select GE-Proton-FontFix in Steam." > $out/README

      mkdir -p $steamcompattool

      # Symlink all top-level entries except files/ and compatibilitytool.vdf
      for item in ${protonSrc}/*; do
        name=$(basename "$item")
        case "$name" in
          files|compatibilitytool.vdf) ;;
          *) ln -s "$item" "$steamcompattool/$name" ;;
        esac
      done

      # Copy and rename compatibilitytool.vdf
      cp ${protonSrc}/compatibilitytool.vdf $steamcompattool/
      chmod u+w $steamcompattool/compatibilitytool.vdf
      substituteInPlace $steamcompattool/compatibilitytool.vdf \
        --replace-fail "GE-Proton" "GE-Proton-FontFix"

      # Build files/ tree — symlink everything except the path to wine libs
      mkdir -p $steamcompattool/files
      for item in ${protonSrc}/files/*; do
        name=$(basename "$item")
        if [ "$name" = "lib" ]; then continue; fi
        ln -s "$item" "$steamcompattool/files/$name"
      done

      mkdir -p $steamcompattool/files/lib
      for item in ${protonSrc}/files/lib/*; do
        name=$(basename "$item")
        if [ "$name" = "wine" ]; then continue; fi
        ln -s "$item" "$steamcompattool/files/lib/$name"
      done

      mkdir -p $steamcompattool/files/lib/wine
      for item in ${protonSrc}/files/lib/wine/*; do
        name=$(basename "$item")
        case "$name" in
          i386-unix|i386-windows|x86_64-unix|x86_64-windows) ;;
          *) ln -s "$item" "$steamcompattool/files/lib/wine/$name" ;;
        esac
      done

      # For each target dir, symlink all files except win32u, then add patched versions
      for arch in i386-unix i386-windows x86_64-unix x86_64-windows; do
        mkdir -p "$steamcompattool/files/lib/wine/$arch"
        for item in ${protonSrc}/files/lib/wine/$arch/*; do
          name=$(basename "$item")
          case "$name" in
            win32u.so|win32u.dll) ;;
            *) ln -s "$item" "$steamcompattool/files/lib/wine/$arch/$name" ;;
          esac
        done
      done

      # Install patched win32u files
      cp ${win32u-x86_64}/win32u.so  $steamcompattool/files/lib/wine/x86_64-unix/
      cp ${win32u-x86_64}/win32u.dll $steamcompattool/files/lib/wine/x86_64-windows/
      cp ${win32u-i386}/win32u.so    $steamcompattool/files/lib/wine/i386-unix/
      cp ${win32u-i386}/win32u.dll   $steamcompattool/files/lib/wine/i386-windows/
    '';

    meta = {
      description = "Proton-GE with Wine font handle limit fix (MAX_FONT_HANDLES 256 -> 5000)";
      homepage = "https://github.com/GloriousEggroll/proton-ge-custom";
      license = lib.licenses.bsd3;
      platforms = ["x86_64-linux"];
    };
  }
