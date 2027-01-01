{
  description = "patchelf overlay that suppresses program-header sorting, for ELFs that NixOS/patchelf#674 corrupts";

  inputs = {
    flake-lib = {
      inputs.nixpkgs.follows = "nixpkgs";
      url = "github:jgus-org/flake-lib/v1";
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    {
      self,
      flake-lib,
      nixpkgs,
      ...
    }:
    {
      overlays.default = _final: prev: {
        cudaPackages = prev.cudaPackages.overrideScope (
          _self: super:
          let
            buildPatchelf = prev.lib.findFirst (
              p: p.pname or "" == "patchelf"
            ) null super.libcufile.nativeBuildInputs;
            buildPatchelfVersion = buildPatchelf.version or "";
          in
          {
            libcufile =
              prev.lib.warnIf (buildPatchelfVersion != "" && prev.lib.versionOlder "0.19.2" buildPatchelfVersion)
                "libcufile builds with patchelf ${buildPatchelfVersion}, newer than 0.19.2, the version carrying the NixOS/patchelf#674 regression. The fix (#668) may have landed, so this overlay may be unnecessary."
                (
                  super.libcufile.overrideAttrs (old: {
                    # Append so this wrapper precedes autoPatchelfHook's patchelf on PATH.
                    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [
                      (prev.runCommand "patchelf-no-sort" { } ''
                        mkdir -p "$out/bin"
                        cat > "$out/bin/patchelf" <<'EOF'
                        #!/bin/sh
                        exec ${if buildPatchelf != null then buildPatchelf else prev.patchelf}/bin/patchelf --no-sort "$@"
                        EOF
                        chmod +x "$out/bin/patchelf"
                      '')
                    ];
                  })
                );
          }
        );
      };
    }
    // flake-lib.lib.eachDefaultLinuxSystem (
      # CUDA's redist publishes libcufile for Linux hosts only.
      system:
      let
        orgFormatting = flake-lib.lib.mkFormatting {
          inherit self system;
        };
      in
      {
        checks =
          let
            checkPkgs = import nixpkgs {
              inherit system;
              config.allowUnfree = true;
              overlays = [ self.overlays.default ];
            };
          in
          {
            inherit (checkPkgs.cudaPackages) libcufile;
            formatting = orgFormatting.check;
          };
        formatter = orgFormatting.formatter;
      }
    );
}
