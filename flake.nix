{
  description = "HoshiWalFX local Outline runtime";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/3c1b4aef12b6d7161428c0a4caf721a9ebc69277";

  outputs = { nixpkgs, ... }: {
    packages = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (system:
      let pkgs = nixpkgs.legacyPackages.${system};
      in {
        outline-runtime = pkgs.python313.withPackages (ps: with ps; [
          numpy
          pillow
          opencv4
          onnxruntime
        ]);
      });
  };
}
