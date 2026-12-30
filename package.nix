# The program as it is in the repository: it brings its own LuaJIT, C library and native libraries, so nothing is compiled.
{ lib, stdenvNoCC }:

let
  system = stdenvNoCC.hostPlatform.parsed.cpu.name;
  # The parts that bin/pdog copies when it runs from a folder that can change (PARTS there), and the licenses.
  parts = [ ./bin ./data ./lua ./page ./licenses (./native + "/linux-${system}") ];
in
stdenvNoCC.mkDerivation {
  pname = "pdog";
  version = "0";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions parts;
  };
  dontConfigure = true;
  dontBuild = true;
  # The binaries are finished: they use the C library beside them, not one of the store.
  dontFixup = true;
  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/pdog $out/share/applications $out/bin
    cp -R . $out/share/pdog/
    ln -s $out/share/pdog/bin/pdog $out/bin/pdog
    cat > $out/share/applications/pdog.desktop <<END
    [Desktop Entry]
    Type=Application
    Name=Pandora's Glass
    Exec=$out/bin/pdog %F
    Icon=$out/share/pdog/data/built_from_source/pdog.png
    END
    runHook postInstall
  '';
  meta = {
    mainProgram = "pdog";
    platforms = [ "x86_64-linux" "aarch64-linux" ];
  };
}
