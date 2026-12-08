{
  alsa-lib,
  autoPatchelfHook,
  fetchurl,
  fontconfig,
  lib,
  stdenv,
}:
let
  version = "0.20.2";
  sources = {
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-iFLm7yoXL0KQIDtsQCvGcNq4C2WW9E2XWN4j5nTO+UA=";
    };
    x86_64-darwin = {
      target = "x86_64-apple-darwin";
      hash = "sha256-T7EYSTE/2CoGYWEu2Rq/0yBIGKCl2mmGWEyTu8lSxqY=";
    };
    aarch64-linux = {
      target = "aarch64-unknown-linux-gnu";
      hash = "sha256-ISxcoyJXUbwN7C/xI4j2OoBZcW0gE8l79Dm6KNX8Phc=";
    };
    x86_64-linux = {
      target = "x86_64-unknown-linux-gnu";
      hash = "sha256-3RTxLLCBxnl5+jFmXF7zAcKE83/K0jge8XFdXDaNsd0=";
    };
  };
  source = sources.${stdenv.hostPlatform.system};
in
stdenv.mkDerivation {
  pname = "leaf";
  inherit version;

  src = fetchurl {
    url = "https://github.com/DeepanshuMishraa/leaf/releases/download/v${version}/leaf-${source.target}.tar.gz";
    inherit (source) hash;
  };

  sourceRoot = ".";

  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    autoPatchelfHook
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    stdenv.cc.cc.lib
  ];

  appendRunpaths = lib.optionals stdenv.hostPlatform.isLinux [
    "${lib.getLib fontconfig}/lib"
  ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 leaf "$out/bin/leaf"
    install -Dm644 LICENSE "$out/share/licenses/leaf/LICENSE"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test "$("$out/bin/leaf" version)" = "leaf ${version}"
    runHook postInstallCheck
  '';

  meta = {
    description = "Read PDFs, Markdown, office files, web articles, and review diffs in the terminal";
    homepage = "https://github.com/DeepanshuMishraa/leaf";
    license = lib.licenses.mit;
    mainProgram = "leaf";
    platforms = builtins.attrNames sources;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
