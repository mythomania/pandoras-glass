{
  description = "everything - the programs its guard collections and its writers of data need";

  # The program itself needs none of this: it runs with what bin/ and native/ have, and so does check/all.

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    # Only Linux: check/javascript/tests/apart and tools/css/apart shut browsers in with Linux namespaces.
    flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" ] (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in
      {
        # mkShell also brings a C compiler: `cpp` for tools/compose_tables.py, `cc` for tools/software/trial_root.js.
        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            # check/javascript/tests/all (run.mjs, browser.mjs, maps.mjs, mistakes.mjs), page/serve.mjs, tools/css/*.mjs
            nodejs_24
            # `tsc` for check/javascript/tests/all. The major version decides what is accepted: 7 here.
            typescript
            # tools/cldr.py, compose_data.py, compose_tables.py, html_data.py, keysyms.py, unicode.py
            python3
            # tools/software/trial_root.js
            bun
            # tools/card/shaders.lua, which is given the paths of `glslang` and `spirv-val`
            glslang
            spirv-tools
            # tools/sources.sh, tools/schemas.sh
            curl
            # check/tests/all, tools/windows/package.lua
            git
            # tools/css/driver.js, tools/films.sh, tools/pictures.sh
            bubblewrap
            # `unshare` and `setpriv` for the two apart scripts, `flock` for check/all
            util-linux
            # `ip` for the two apart scripts
            iproute2
          ];
          # check/javascript/tests/all and tools/css/*.mjs read these. The browsers aren't on PATH, so that `firefox`
          # typed in this folder stays the one of whoever types it. CHROMIUM= FIREFOX= runs the collection without them.
          CHROMIUM = "${pkgs.chromium}/bin/chromium";
          FIREFOX = "${pkgs.firefox}/bin/firefox";
        };
      }
    );
}
