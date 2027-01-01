# patchelf-no-sort

A Nix flake publishing an overlay that gives `cudaPackages.libcufile` a `patchelf` with `--no-sort`. This avoids the ELF layout breakage in [NixOS/patchelf#674](https://github.com/NixOS/patchelf/issues/674) during program-header sorting.

## Outputs

`overlays.default` substitutes the wrapper for the `patchelf` that `cudaPackages.libcufile` builds with. The overlay defers every reference to the consuming package set, so it needs no CUDA configuration of its own.

## Consuming

```nix
pkgs = import nixpkgs {
  inherit system;
  config = { cudaSupport = true; allowUnfree = true; };
  overlays = [ patchelf-no-sort.overlays.default ];
};
```

## Sharp edges

- The flag suppresses the program-header reordering patchelf does when it must make room for a longer RUNPATH. On NVIDIA's prebuilt `gdscheck` that reordering leaves two `PT_LOAD` segments straddling the insertion point, and patchelf aborts with `assert(splitIndex == -1)`.
- The overlay covers only `cudaPackages.libcufile`. Other packages reaching the same assertion need their own override.
- `patchelfFlags` is not an alternative for this package. The `addDriverRunpath` hook hard-codes its patchelf arguments, so the flag reaches this package only by shadowing the tool on `PATH`.
- Evaluation warns when the patchelf in `cudaPackages.libcufile`'s build inputs is later than 0.19.2. Re-check whether [the upstream fix](https://github.com/NixOS/patchelf/pull/668) has landed at that point.

See [LICENSE.md](LICENSE.md) for licensing and copyright, and [NOTICE.md](NOTICE.md) for the terms of upstream and distributed artifacts.
