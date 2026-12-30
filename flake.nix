{
  description = "Pandora's Glass - the programs that its guard collections and its writers of data need";

  # The program itself needs none of this: it runs with what bin/ and native/ have, and so does lua/annotated_lua/all.lua.

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    # Only Linux: lua/pdog_tests/apart.lua shuts browsers in with Linux namespaces.
    flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" ] (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in
      {
        packages.default = pkgs.callPackage ./package.nix { };

        # mkShell also brings a C compiler: `cc` for data/tests/software/trial_root.js.
        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            # lua/annotated_lua/javascript/tests/all.lua (run.mjs, browser.mjs, maps.mjs, mistakes.mjs), page/serve.mjs, data/browsers/*.mjs
            nodejs_24
            # `tsc` for lua/annotated_lua/javascript/tests/all.lua. The major version decides what is accepted: 7 here.
            typescript
            # data/tests/software/trial_root.js
            bun
            # lua/gpu/from_khronos/shaders.lua, which is given the paths of `glslang` and `spirv-val`
            glslang
            spirv-tools
            # lua/built_from_source/pinned_downloads.lua, lua/data/from_schemastore.lua
            curl
            # lua/annotated_lua/tests/all.lua, lua/windows/packaged/package.lua
            git
            # lua/built_from_source/ffmpeg_build.lua, lua/built_from_source/image_encoder_build.lua
            bubblewrap
            # `unshare` and `setpriv` for lua/pdog_tests/apart.lua
            util-linux
            # `ip` for lua/pdog_tests/apart.lua
            iproute2
          ];
          # lua/annotated_lua/javascript/tests/all.lua and data/browsers/*.mjs read these. The browsers aren't on PATH, so that `firefox`
          # typed in this folder stays the one of whoever types it. CHROMIUM= FIREFOX= runs the collection without them.
          CHROMIUM = "${pkgs.chromium}/bin/chromium";
          FIREFOX = "${pkgs.firefox}/bin/firefox";
        };
      }
    );
}
