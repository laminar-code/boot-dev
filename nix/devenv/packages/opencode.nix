# opencode is installed from the official release binaries rather than from
# nixpkgs. nixpkgs lags several releases behind, and the upstream flake builds
# from source via a network-dependent `bun install` fixed-output derivation
# whose recorded hash does not reproduce in all environments.
{
  lib,
  stdenv,
  fetchurl,
  patchelf,
  makeBinaryWrapper,
  ripgrep,
  wayland,
}:

let
  version = "2.4.3";

  releases = {
    x86_64-linux = {
      url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-x64.tar.gz";
      hash = "sha256-G/UJ6AVbAGk78U0WI/10cSp8bBB1ZeKs84BElE51Ndc=";
    };
    aarch64-linux = {
      url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-arm64.tar.gz";
      hash = "sha256-bHOQo5GRewwkGhUwsu+0CsclXZosSd02P1x9yBeK2us=";
    };
  };

  release = releases.${stdenv.hostPlatform.system} or (throw "opencode: unsupported system ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "opencode";
  inherit version;

  src = fetchurl release;

  nativeBuildInputs = [
    patchelf
    makeBinaryWrapper
  ];

  # The release tarball contains a single prebuilt binary at its root.
  setSourceRoot = "sourceRoot=$(pwd)";
  dontConfigure = true;
  dontBuild = true;
  # Stripping destroys the Bun single-file executable's appended bundle.
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 opencode $out/bin/opencode
    ln -s opencode $out/bin/opencode2
    runHook postInstall
  '';

  postFixup = ''
    # autoPatchelfHook corrupts Bun's appended bundle (the binary starts
    # reporting a bogus version), so only rewrite the ELF interpreter needed
    # for NixOS. Runtime libraries are supplied via LD_LIBRARY_PATH instead.
    patchelf --set-interpreter "$(cat $NIX_CC/nix-support/dynamic-linker)" \
      $out/bin/opencode

    # OpenTUI dlopens Wayland for clipboard images; ripgrep is used by tools.
    wrapProgram $out/bin/opencode \
      --prefix PATH : ${lib.makeBinPath [ ripgrep ]} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ wayland ]}
  '';

  meta = {
    description = "The open source coding agent";
    homepage = "https://opencode.ai";
    license = lib.licenses.mit;
    mainProgram = "opencode";
    platforms = lib.attrNames releases;
  };
}
