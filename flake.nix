{
  description = "A very basic flake";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
  };

  outputs = inputs:
    let
      lib = inputs.nixpkgs.lib;
    in
    {
      packages = builtins.mapAttrs (system: _:
        let
          pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfreePredicate = pkg: lib.getName pkg == "palemoon";
          };
        in
        {
          hello = pkgs.hello;

          default = inputs.self.packages.${system}.hello;
        }
        // lib.optionalAttrs (lib.elem system [ "x86_64-linux" ]) {
          basilisk = pkgs.callPackage ./pkgs/basilisk { };
          palemoon = pkgs.callPackage ./pkgs/palemoon { };
        }) inputs.nixpkgs.legacyPackages;
    };
}
