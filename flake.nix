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
        cudaPackages =
          prev.lib.warnIf (prev.lib.versionOlder "0.19.2" prev.patchelf.version)
            "patchelf ${prev.patchelf.version} is newer than 0.19.2, the version carrying the NixOS/patchelf#674 regression. The fix (#668) may have landed, so this overlay may be unnecessary."
            (
              prev.cudaPackages.overrideScope (
                _self: super: {
                  libcufile = super.libcufile.overrideAttrs (old: {
                    # Append rather than prepend: the last nativeBuildInputs entry wins on PATH, which puts this ahead of the patchelf that autoPatchelfHook brings in. Shadowing the tool is the only route. The addDriverRunpath hook hard-codes its patchelf arguments, so patchelfFlags cannot reach this package.
                    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [
                      (prev.runCommand "patchelf-no-sort" { } ''
                        mkdir -p "$out/bin"
                        cat > "$out/bin/patchelf" <<'EOF'
                        #!/bin/sh
                        exec ${prev.patchelf}/bin/patchelf --no-sort "$@"
                        EOF
                        chmod +x "$out/bin/patchelf"
                      '')
                    ];
                  });
                }
              )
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
