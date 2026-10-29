{ lib, pkgs, config, nixpkgs-mongodb, secretForHost, ... }:
let
  useFerretDB = false;
in
{
  services.librechat = {
    enable = true;
    meilisearch.enable = true;

    # see https://www.librechat.ai/docs/configuration/authentication#create-user-script
    env.ALLOW_REGISTRATION = false;
    env.ALLOW_UNVERIFIED_EMAIL_LOGIN = false;

    # see https://www.librechat.ai/docs/configuration/dotenv#credentials-configuration
    # CREDS_KEY, JWT_SECRET, JWT_REFRESH_SECRET: openssl rand -hex 32
    # CREDS_IV, MEILI_MASTER_KE6d1b04a92f0b40d07f9a27cfb9b958e9
    credentialsFile = "${secretForHost}/librechat.env";

    enableLocalDB = !useFerretDB;
    # use local FerretDB
    env.MONGO_URI = lib.mkIf useFerretDB "mongodb://localhost:27017";

    settings = {
      version = "1.3.18";
      cache = true;
      endpoints.custom = [ {
        name = "Ollama";
        apiKey = "ollama";  # ignored
        baseURL = "http://localhost:11434/v1/";

        modelDisplayLabel = "Ollama";
        models.default = [
          "qwen8.3"
        ];
        # fetch full list of models from Ollama,
        # name of this endpoint config must start with "ollama"
        models.fetch = true;

        # use current model for everything, so we don't have to load another one
        titleConvo = true;
        titleModel = "current_model";
        summarize = false;
        summaryModel = "current_model";
      } ];
    };
  };

  services.meilisearch = {
    enable = true;
    # service is already using LoadCredential for that. Nice!
    masterKeyFile = "${secretForHost}/meilisearch-master-key";
  };

  nixpkgs.allowUnfreeByName = lib.mkIf (!useFerretDB) [
    "mongodb"
  ];
  # MongoDB is unfree so Hydra won't build it. Let's pin it so we don't have to rebuild
  # it all the time.
  nixpkgs.overlays = [ (final: prev: let
    inherit (prev.stdenv.hostPlatform) system;
    #pkgs = nixpkgs-mongodb.legacyPackages.${system};
    pkgs = import nixpkgs-mongodb { config.allowUnfree = true; inherit system; };
  in {
    inherit (pkgs) mongodb;
  }) ];

  services.ferretdb = lib.mkIf useFerretDB {
    enable = true;
    settings = {
      # default for NixOS is SQLite, which is fine for us
    };
  };

  environment.systemPackages = let
    inherit (lib) getBin;
    inherit (pkgs) librechat;
    cfg = config.services.librechat;

    # This doesn't work. It fails with this error:
    #  error: [registerUser] Error in registering user: findAndModify: support for field "fields" with value &{map[backupCodes:1 password:1 ...] false 0} is not implemented yet
    #  -> probably related to FerretDB...
    #  -> Yes, works with real MongoDB.
    createUserScript = pkgs.writeShellScriptBin "librechat-create-user" ''
      cd /var/lib/librechat
      args=(-u librechat)
      args+=("CONFIG_PATH=${cfg.env.CONFIG_PATH}")
      args+=("LIBRECHAT_LOG_DIR=${cfg.env.LIBRECHAT_LOG_DIR}")
      args+=("MONGO_URI=${cfg.env.MONGO_URI}")
      args+=(NODE_PATH=${librechat}/lib/node_modules/LibreChat/node_modules)
      args+=(-- ${getBin librechat.nodejs}/bin/node ${librechat.src}/config/create-user.js)
      set -x
      sudo "''${args[@]}" "$@"
    '';
  in [
    createUserScript
  ];
}
