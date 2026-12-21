{
  inputs = {
    nixpkgs.url = "github:cachix/devenv-nixpkgs/rolling";
    devenv.url = "github:cachix/devenv";
  };

  outputs = { self, nixpkgs, devenv, ... }@inputs:
  let
    # system = "x86_64-linux";
    # The following line requires --no-pure-eval to work
    system = builtins.currentSystem;
    pkgs = nixpkgs.legacyPackages.${system};
    # Install from the official release binaries (see packages/opencode.nix) to
    # avoid upstream flake source builds with brittle/unreproducible hashes.
    opencode2 = pkgs.callPackage ./packages/opencode.nix { };

    # Keep devenv's per-project state out of the working directory. This flake
    # already requires --no-pure-eval, so HOME is available at evaluate time.
    homeDir = builtins.getEnv "HOME";
    devenvDotfile =
      if homeDir == "" then
        throw "nix/devenv requires --no-pure-eval so HOME can be resolved"
      else
        "${homeDir}/.devenv";

    mkShell = modules: devenv.lib.mkShell {
      inherit inputs pkgs;
      modules = [
        {
          devenv.dotfile = devenvDotfile;
        }
      ] ++ modules;
    };
  in
  {
    packages.${system} = {
      java-devenv-up = self.devShells.${system}.java.config.procfileScript;
      java-devenv-test = self.devShells.${system}.java.config.test;

      python-devenv-up = self.devShells.${system}.python.config.procfileScript;
      python-devenv-test = self.devShells.${system}.python.config.test;
      
      node-devenv-up = self.devShells.${system}.node.config.procfileScript;
      node-devenv-test = self.devShells.${system}.node.config.test;
    };

    devShells.${system} = {
      java = mkShell [
          ({ pkgs, config, ... }: {
            packages = with pkgs; [
              # language packages
              zulu
              clojure
              babashka

              # database drivers
              postgresql_jdbc
              sqlite-jdbc
              oracle-instantclient
            ];
            enterShell = ''
              echo Java shell...
            '';
          })
      ];

      python = mkShell [
          ({ pkgs, config, ... }: {
            packages = with pkgs; [ 
              gcc
              stdenv.cc.cc
              (python3.withPackages (ps: with ps; [
                pip
                setuptools
                virtualenv
              ]))
            ];
            enterShell = ''
              echo Python shell...
              export LD_LIBRARY_PATH=${pkgs.lib.makeLibraryPath [
                pkgs.stdenv.cc.cc
              ]}
	      
	      # Spoof a standard curl User-Agent to bypass the crates.io blocklist
              export PIP_HTTP_HEADERS='{"User-Agent": "curl/8.0.0"}'
             
	      if [ ! -d "venv" ]; then
    		virtualenv --quiet venv
  	      fi
              source ./venv/bin/activate > /dev/null

              pip install --quiet --upgrade pip
            '';
          })
      ];

      keeper = mkShell [
          ({ pkgs, config, ... }: {
            packages = with pkgs; [ 
              gcc
              stdenv.cc.cc
              # keeper-mlkem only publishes wheels through Python 3.13. Using
              # the default 3.14 forces a local C extension build on first run.
              (python313.withPackages (ps: with ps; [
                pip
                setuptools
                virtualenv
              ]))
            ];
            enterShell = ''
              echo Keeper shell...
              export LD_LIBRARY_PATH=${pkgs.lib.makeLibraryPath [
                pkgs.stdenv.cc.cc
              ]}
              export PIP_DISABLE_PIP_VERSION_CHECK=1

              # Spoof a standard curl User-Agent to bypass the crates.io blocklist
              export PIP_HTTP_HEADERS='{"User-Agent": "curl/8.0.0"}'

              # Use one canonical Keeper venv, independent of the caller's cwd.
              KEEPER_VENV=''${HOME}/.keeper/venv-keeper
              mkdir -p "$(dirname "$KEEPER_VENV")"
              if [ ! -d "$KEEPER_VENV" ]; then
                virtualenv --quiet "$KEEPER_VENV"
              fi
              source "$KEEPER_VENV/bin/activate" > /dev/null
              python -m pip install --quiet --no-cache-dir --only-binary=:all: --no-binary=keeper-mlkem keepercommander==18.1.12
              echo You can now run keeper commands directly with keeper,
	      echo or enter the shell with 'keeper shell' or the TUI with
	      echo 'keeper ss'.
            '';
          })
      ];
      
      javascript = mkShell [
          ({ pkgs, config, ... }: {
            packages = with pkgs; [ 
              bun
              pnpm
            ];
            enterShell = ''
              echo JavaScript shell...
            '';
          })
      ];

      go = mkShell [
          ({ pkgs, config, ... }: {
            packages = with pkgs; [ 
              go
            ];
            enterShell = ''
              echo Go shell...
            '';
          })
      ];

      ai = mkShell [
          ({ pkgs, config, ... }: {
            packages = with pkgs; [ 
              # javascript
              bun
              pnpm

              # language packages
              zulu
              clojure
              babashka

              # databases
              sqlite
              postgresql

              # database drivers
              postgresql_jdbc
              sqlite-jdbc
              oracle-instantclient
              
              # ai tools (nixpkgs still ships 1.x)
              opencode2
            ];
            enterShell = ''
              echo AI shell...
            '';
          })
      ];

      db = mkShell [
          ({ pkgs, config, ... }: {
            packages = with pkgs; [ 
              # databases
              sqlite
              postgresql

              # database drivers
              postgresql_jdbc
              sqlite-jdbc
              oracle-instantclient

              # tools
              uv
              lazysql
              harlequin
            ];
            enterShell = ''
              echo DB shell...
            '';
          })
      ];

      cloud = mkShell [
          ({ pkgs, config, ... }: {
            packages = with pkgs; [ 
              s3cmd
            ];
            enterShell = ''
              echo Cloud shell...
            '';
          })
      ];
      
      tor = mkShell [
          ({ pkgs, config, ... }: {
            packages = with pkgs; [ 
              torbrowser-launcher
            ];
            enterShell = ''
              echo Tor shell...
            '';
          })
      ];

    };
  };
}

