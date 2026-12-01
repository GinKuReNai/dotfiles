{
  description = "Shared macOS CLI packages";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nix-darwin, ... }: let
    mkMac = platform: nix-darwin.lib.darwinSystem {
      modules = [
        ({ lib, pkgs, ... }: let
          dockerDesktop = pkgs.stdenvNoCC.mkDerivation {
            pname = "docker-desktop";
            version = "4.60.1";
            src = pkgs.fetchurl {
              url = "https://desktop.docker.com/mac/main/${if platform == "aarch64-darwin" then "arm64" else "amd64"}/218372/Docker.dmg";
              sha256 = if platform == "aarch64-darwin" then "6571c2b72f0d0bd98e516e82105ecca056733a8cb0183669a75c29275019d24c" else "9be0b4635d64d9800c2321b8a02978a2b25312df18a1e7a96e939decc753a050";
            };
            nativeBuildInputs = [ pkgs.undmg ];
            sourceRoot = ".";
            dontFixup = true;
            installPhase = "mkdir -p $out/Applications; cp -R Docker.app $out/Applications/";
            meta.license = lib.licenses.unfree;
          };
          chatgptDesktop = pkgs.stdenvNoCC.mkDerivation {
            pname = "chatgpt";
            version = "26.1120.50957";
            src = pkgs.fetchurl {
              url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-${if platform == "aarch64-darwin" then "arm64" else "x64"}-26.1120.50957.zip";
              sha256 = if platform == "aarch64-darwin" then "2c16671fcaad5291a2f6be135e1282961d5342639c3db55514a1af1a881dde6f" else "22ea841290d2767dd133f0f45fdd950bb5582c06f5df2c8796e17c967b6db8b0";
            };
            nativeBuildInputs = [ pkgs.unzip ];
            dontFixup = true;

            sourceRoot = ".";
            installPhase = "mkdir -p $out/Applications; cp -R ChatGPT.app $out/Applications/";
            meta.license = lib.licenses.unfree;
          };
          codexBinary = pkgs.stdenvNoCC.mkDerivation {
            pname = "codex";
            version = "0.166.0";
            src = pkgs.fetchurl {
              url = "https://github.com/openai/codex/releases/download/rust-v0.166.0/codex-package-aarch64-apple-darwin.tar.gz";
              sha256 = "55a440cb579f970abe7c79ab181e54b0ea4c419be99f333bbd868eebac9c21f0";
            };
            sourceRoot = ".";
            installPhase = "mkdir -p $out; cp -R bin codex-path codex-resources codex-package.json $out/";
          };
          screenresolution = pkgs.stdenv.mkDerivation {
            pname = "screenresolution";
            version = "1.6";
            src = pkgs.fetchurl {
              url = "https://github.com/jhford/screenresolution/archive/v1.6.tar.gz";
              sha256 = "d3761663eaf585b014391a30a77c9494a6404e78e8a4863383e12c59b0f539eb";
            };
            makeFlags = [ "CC=cc" "ARCH_FLAGS=" "PREFIX=$(out)" ];
            meta = {
              license = lib.licenses.gpl2Only;
              platforms = lib.platforms.darwin;
            };
          };
        in {
          nixpkgs.hostPlatform = platform;
          nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "terraform" "chatgpt" "docker-desktop" ];
          system.stateVersion = 7;

          # Keep the daemon managed by the standalone Nix installer.
          nix.enable = false;

          environment.pathsToLink = [ "/share/zsh-syntax-highlighting" ];

          fonts.packages = [ pkgs.nerd-fonts.hack ];

          environment.systemPackages = with pkgs; [
            age
            aerospace
            awscli2
            (coder.override { channel = "mainline"; })
            (if platform == "aarch64-darwin" then codexBinary else pkgs.codex)
            chatgptDesktop
            curl
            dockerDesktop
            fastfetch
            ffmpeg
            fish
            gh
            gnupg
            go-task
            google-cloud-sdk
            goose
            imagemagick
            jankyborders
            jq
            lazydocker
            lazygit
            lazysql
            marp-cli
            neovim
            nextdns
            nodejs_24
            opencode
            php84
            php84.packages.composer
            pinentry_mac
            pkg-config
            ripgrep
            screenresolution
            sops
            starship
            terraform
            terraform-ls
            tmux
            tree
            tree-sitter
            wget
            zsh-autosuggestions
            zsh-completions
            zsh-syntax-highlighting
          ];
        })
      ];
    };
  in {
    darwinConfigurations = {
      apple-silicon = mkMac "aarch64-darwin";
      intel = mkMac "x86_64-darwin";
    };
  };
}
