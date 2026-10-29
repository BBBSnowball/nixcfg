{ pkgs ? import <nixpkgs> {} }:
with pkgs;
let inherit (pkgs) lib; in
rec {
  # We need this fix:
  # https://github.com/pyproject-nix/pyproject.nix/issues/458
  # https://github.com/pyproject-nix/pyproject.nix/commit/489adad94b0360044ae9b16f5265925f73d439f0
  pyproject-nix-src = fetchFromGitHub {
    owner = "pyproject-nix";
    repo = "pyproject.nix";
    rev = "489adad94b0360044ae9b16f5265925f73d439f0";
    hash = "sha256-oZ055iZrhdr6BemnmU825xz3AlGIoYHdPJgPKFaKXo0=";
  };
  pyproject-nix = import pyproject-nix-src {
    inherit lib;
  };

  uv2nix-src = fetchFromGitHub {
    owner = "pyproject-nix";
    repo = "uv2nix";
    rev = "3583e037163491ecd833f1d5d3eedf3869543c5d";
    hash = "sha256-gt9JBkYjZAEvGwCG7RMAAAr0j2RsaRmOMj/vV0briXk=";
  };
  uv2nix = import uv2nix-src {
    inherit pyproject-nix lib;
  };

  pyproject-build-systems-src = fetchFromGitHub {
    owner = "pyproject-nix";
    repo = "build-system-pkgs";
    rev = "7dba6dbc73120e15b558754c26024f6c93015dd7";
    hash = "sha256-nysSwVVjG4hKoOjhjvE6U5lIKA8sEr1d1QzEfZsannU=";
  };
  pyproject-build-systems = import pyproject-build-systems-src {
    inherit pyproject-nix uv2nix lib;
  };
}
