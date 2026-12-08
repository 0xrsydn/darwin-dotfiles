{
  fetchurl,
  lib,
  stdenv,
}:
let
  version = "0.16.7";
  sources = {
    aarch64-darwin = {
      arch = "arm64";
      hash = "sha256-Y9lRkIM689Cm5X+CZDzlvPbb3bFSr6dNbyiK1rqA9Uc=";
    };
    x86_64-darwin = {
      arch = "x64";
      hash = "sha256-LMhGCsOufaqB8BRmP4m58HUtoBXQbE+Tlhs3jbB/NFE=";
    };
  };
  source = sources.${stdenv.hostPlatform.system};
in
stdenv.mkDerivation {
  pname = "terminal-browser";
  inherit version;

  src = fetchurl {
    url = "https://terminal-browser.sh/install/dl/stable/v${version}/terminal-browser-darwin-${source.arch}.tar.gz";
    inherit (source) hash;
  };

  sourceRoot = "terminal-browser";

  # The tarball was made with bsdtar and stores each file's code-signing
  # xattrs as AppleDouble `._*` entries. GNU tar (used by stdenv) writes them
  # out as real files, and inside the Electron framework they break the
  # bundle's sealed resources ("a sealed resource is missing or invalid").
  # Drop them before anything runs the app: macOS caches a failed signature
  # check for a path, and the store cannot hold xattrs anyway.
  postUnpack = ''
    find "$sourceRoot" -name '._*' -type f -delete
  '';

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  # Every Mach-O file (Electron app, native-scroll-helper, agent-browser,
  # .node addons) is Developer ID signed with the hardened runtime. Skip
  # fixup so nothing rewrites, strips, or re-signs them, and so the
  # `#!/bin/sh` launcher keeps its upstream shebang.
  dontFixup = true;

  # bin/terminal-browser resolves its own symlinks and finds the Electron
  # app, cli/dist/main.js, and native helpers relative to the real file, so
  # the whole tree is kept together and wrapped to disable telemetry and
  # crash reporting on every invocation.
  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib" "$out/bin"
    cp -a . "$out/lib/terminal-browser"
    cat > "$out/bin/terminal-browser" <<EOF
    #!/bin/sh
    export DO_NOT_TRACK=1
    export TERMINAL_BROWSER_NO_TELEMETRY=1
    exec "$out/lib/terminal-browser/bin/terminal-browser" "\$@"
    EOF
    chmod +x "$out/bin/terminal-browser"

    runHook postInstall
  '';

  # Do not execute the app here. Launching the Electron binary makes macOS
  # attach a protected `com.apple.macl` xattr to the .app bundle, and Nix
  # then fails to canonicalise $out ("clearing flags of path ...: Operation
  # not permitted"). Check the signatures and the launcher statically.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    root="$out/lib/terminal-browser"
    test "$(cat "$root/VERSION")" = "v${version}"
    sh -n "$out/bin/terminal-browser"
    sh -n "$root/bin/terminal-browser"
    test -f "$root/cli/dist/main.js"
    test -x "$root/bin/native-scroll-helper"
    test ! -e "$root/electron/terminal-browser.app/Contents/._Info.plist"
    /usr/bin/codesign --verify --deep --strict "$root/electron/terminal-browser.app"
    /usr/bin/codesign --verify --strict "$root/bin/native-scroll-helper"
    /usr/bin/codesign --verify --strict "$root/agent-browser/bin/agent-browser"
    runHook postInstallCheck
  '';

  meta = {
    description = "Web browser that renders inside terminal panes";
    homepage = "https://terminal-browser.sh";
    license = lib.licenses.mit;
    mainProgram = "terminal-browser";
    platforms = builtins.attrNames sources;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
