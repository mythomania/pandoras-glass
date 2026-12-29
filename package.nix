# The program as it is in the repository: it brings its own LuaJIT, C library and native libraries, so nothing is compiled.
{ lib, stdenvNoCC }:

let
  system = stdenvNoCC.hostPlatform.parsed.cpu.name;
  # The parts that bin/everything copies when it runs from a folder that can change (PARTS there), and the licenses.
  parts = [ ./bin ./check ./data ./lua ./page ./tools/claims ./licenses (./native + "/linux-${system}") ];
in
stdenvNoCC.mkDerivation {
  pname = "everything";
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
    mkdir -p $out/share/everything $out/share/applications $out/bin
    cp -R . $out/share/everything/
    ln -s $out/share/everything/bin/everything $out/bin/everything
    cat > $out/share/applications/everything.desktop <<END
    [Desktop Entry]
    Type=Application
    Name=Everything
    Exec=$out/bin/everything %F
    END
    runHook postInstall
  '';
  meta = {
    mainProgram = "everything";
    platforms = [ "x86_64-linux" "aarch64-linux" ];
  };
}
