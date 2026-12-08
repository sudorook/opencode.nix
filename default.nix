# OpenCode 2 (>= 2.3, < 3) with OpenRouter zero-data-retention models, generated
# agents and commands (./prompts) and permission rules. Tuned through
# programs.opencode.* (catalog, roles, tools, bashRules).
{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkOption mkPackageOption types;
  cfg = config.programs.opencode;

  # ── Permission rules (one ordered list; last match wins) ──────────
  rule = action: resource: effect: {inherit action resource effect;};
  rules = action: pairs:
    map (p: rule action (builtins.elemAt p 0) (builtins.elemAt p 1)) pairs;

  # ── Default models ────────────────────────────────────────────────
  no4bit = {quantizations = ["fp8" "bf16" "fp16" "unknown"];}; # fp4 also covers nvfp4

  defaultCatalog = {
    deepseek = {
      id = "deepseek/deepseek-v4.1-flash-1017";
      name = "DeepSeek V4.1 Flash 1017";
      context = 256000;
      maxContext = 1000000;
      options.reasoning.effort = "high";
      options.provider = no4bit // {ignore = ["featherless"];}; # 262K ctx / 32K maxout
    };
    glm = {
      id = "z-ai/glm-5.3";
      name = "GLM-5.3";
      context = 400000;
      maxContext = 1000000; # Venice
      options = {
        reasoning.effort = "high";
        provider = no4bit // {ignore = ["io-net" "reka" "featherless"];}; # 262K-window endpoints
      };
    };
    glmFlash = {
      id = "z-ai/glm-5.3-flash";
      name = "GLM-5.3 Flash";
      context = 256000;
      maxContext = 1000000; # under StreamLake's 1024000
      options.provider = no4bit // {ignore = ["tenstorrent"];}; # 262K window
    };
    haiku = {
      id = "anthropic/claude-haiku-5.5";
      name = "Claude Haiku 5.5";
      context = 100000; # 5x price at >=100K prompt tokens
      maxContext = 1000000;
    };
    kimi = {
      id = "moonshotai/kimi-k3.1-pro";
      name = "Kimi K3.1 Pro";
      context = 400000;
      maxContext = 1000000;
      options.reasoning.effort = "high";
      options.provider = {
        # mxfp4 is Moonshot's own serving format, not a third-party recompression
        quantizations = ["mxfp4" "fp8" "bf16" "fp16" "unknown"];
        ignore = [
          "moonshotai/highspeed" # priority tier, 2x price
          "inference-net/fast" # priority tier
          "inference-net/us/fast" # priority tier
          "amazon-bedrock" # 2-2.2x price
        ];
      };
    };
    opus = {
      id = "anthropic/claude-opus-5.5";
      name = "Claude Opus 5.5";
      context = 400000;
      maxContext = 1000000;
      options.reasoning.effort = "high";
    };
    sonnet = {
      id = "anthropic/claude-sonnet-5.5";
      name = "Claude Sonnet 5.5";
      context = 400000;
      maxContext = 1000000;
      options.reasoning.effort = "xhigh";
    };
  };

  modelType = types.submodule {
    options = {
      id = mkOption {type = types.str;};
      name = mkOption {type = types.str;};
      context = mkOption {
        type = types.ints.positive;
        description = "Global default limit.context.";
      };
      maxContext = mkOption {
        type = types.ints.positive;
        description = "Smallest window among the ZDR endpoints in use (used by the `max` preset).";
      };
      options = mkOption {
        type = types.attrsOf types.anything;
        default = {};
        description = "OpenRouter model settings (V2 `settings`). ZDR is always added.";
      };
    };
  };

  # ── Default bash rules (last match wins; "*": "allow" is prepended) ─
  defaultBashRules = [
    ["sudo" "deny"]
    ["sudo *" "deny"]
    ["su" "deny"]
    ["su *" "deny"]
    ["doas *" "deny"]
    ["pkexec *" "deny"]
    ["run0 *" "deny"]
    ["env *" "ask"]
    ["command *" "ask"]
    ["exec *" "ask"]
    ["bash -c *" "ask"]
    ["sh -c *" "ask"]
    ["xargs *" "ask"]
    ["dd *" "deny"]
    ["mkfs*" "deny"]
    ["wipefs *" "deny"]
    ["shred *" "deny"]
    ["zfs *" "deny"]
    ["zpool *" "deny"]
    ["cryptsetup *" "deny"]
    ["rm *" "ask"]
    ["find * -delete*" "ask"]
    ["find * -exec*" "ask"]
    ["git -C *" "ask"]
    ["git -c *" "ask"]
    ["git push" "deny"]
    ["git push *" "deny"]
    ["git reset --hard*" "deny"]
    ["git clean" "deny"]
    ["git clean *" "deny"]
    ["git filter-branch *" "deny"]
    ["git filter-repo *" "deny"]
    ["git checkout -- *" "ask"]
    ["git restore *" "ask"]
    ["git stash drop*" "ask"]
    ["git stash clear*" "ask"]
    ["git branch -D *" "ask"]
    ["git worktree remove*" "ask"]
    ["curl *" "ask"]
    ["wget *" "ask"]
    ["ssh *" "ask"]
    ["scp *" "ask"]
    ["rsync *" "ask"]
    ["nixos-rebuild*" "deny"]
    ["nix-channel*" "deny"]
    ["nix-env *" "deny"]
    ["nix profile *" "deny"]
    ["nix-collect-garbage*" "deny"]
    ["nix store gc*" "deny"]
    ["nix store delete*" "deny"]
    ["home-manager *" "ask"]
    ["systemctl *" "ask"]
    ["reboot*" "deny"]
    ["poweroff*" "deny"]
    ["shutdown*" "deny"]
    ["halt*" "deny"]
    ["docker *" "ask"]
    ["podman *" "ask"]
    ["*--privileged*" "deny"]
  ];
  secretGuards = [
    ["*auth.json*" "deny"]
    ["*OPENROUTER_API_KEY*" "deny"]
    ["*/proc/*/environ*" "deny"]
    ["*.local/share/opencode*" "deny"]
    ["env" "ask"]
    ["printenv*" "ask"]
    ["export -p*" "ask"]
    ["declare *" "ask"]
  ];

  defaultTools = with pkgs; [
    clang-tools
    neocmakelsp
    gersemi
    rust-analyzer
    rustc
    cargo
    rustfmt
    clippy
    pyright
    ruff
    air-formatter
    bash-language-server
    shellcheck
    shfmt
    lua-language-server
    stylua
    vscode-langservers-extracted
    prettier
    hadolint
    nixd
    alejandra
    yaml-language-server
    taplo
  ];

  # ── Derived config ────────────────────────────────────────────────
  ref = m: "openrouter/${m.id}";
  role = r: cfg.catalog.${cfg.roles.${r}};
  zdr = {
    zdr = true;
    data_collection = "deny";
  };

  # V2 doesn't send agent request bodies, so reasoning effort is a model variant,
  # chosen per session (provider/model#high), not tied to any agent.
  reasoningVariant = "high";

  spec = context: m: {
    inherit (m) name;
    limit = {
      inherit context;
      output = cfg.outputCap;
    };
    settings = lib.recursiveUpdate m.options {provider = zdr;};
    variants = [
      {
        id = reasoningVariant;
        settings.reasoning.effort = "high";
      }
    ];
  };
  providerModelsAt = pick:
    lib.mapAttrs' (_: m: lib.nameValuePair m.id (spec (pick m) m)) cfg.catalog;

  # Compaction keeps 15% of the window free (at least 16K); `max` stays under every real window.
  profiles = {
    default = m: m.context;
    large = m: lib.min (2 * m.context) m.maxContext;
    max = m: m.maxContext;
  };
  profileFiles = lib.mapAttrs (n: pick:
    pkgs.writeText "opencode-profile-${n}.json"
    (builtins.toJSON {providers.openrouter.models = providerModelsAt pick;}))
  profiles;
  profileCmd = pkgs.writeShellScriptBin "opencode-profile" ''
    case "''${1:-}" in
      ${lib.concatMapStringsSep "\n  " (n: "${n}) cat ${profileFiles.${n}} ;;") (lib.attrNames profiles)}
      *) echo "usage: opencode-profile {${lib.concatStringsSep "|" (lib.attrNames profiles)}}" >&2; exit 1 ;;
    esac
  '';

  # ── Free-write zones ──────────────────────────────────────────────
  # opencode wildcards: * spans / (so "~/.opencode/plan/*" covers documents at any depth).
  # ~ is expanded for read/edit/external_directory, never for shell.
  planRules = [
    ["~/.opencode/plan" "allow"]
    ["~/.opencode/plan/*" "allow"]
  ];
  tmpRules = [
    ["/tmp" "allow"]
    ["/tmp/*" "allow"]
  ];

  permissions =
    rules "read" [
      ["*" "allow"]
      ["*.env" "deny"]
      ["*.env.*" "deny"]
      ["*.env.example" "allow"]
      ["*/opencode/auth.json" "deny"]
      ["*/.local/share/opencode/opencode*.db*" "deny"] # V2 credential store
    ]
    ++ [
      (rule "edit" "*" "ask")
      (rule "glob" "*" "allow")
      (rule "grep" "*" "allow")
      (rule "question" "*" "allow")
      (rule "webfetch" "*" "ask")
      (rule "websearch" "*" "deny") # outside OpenRouter ZDR
    ]
    ++ rules "external_directory" ([["*" "ask"]] ++ planRules ++ tmpRules)
    ++ rules "subagent" [["*" "deny"] ["researcher" "allow"]]
    ++ rules "shell" ([["*" "allow"]] ++ cfg.bashRules);

  planPermissions =
    rules "edit" ([["*" "deny"]] ++ planRules)
    ++ rules "shell" (
      [["*" "ask"]]
      ++ map (c: [c "allow"]) cfg.readOnlyBash
      ++ cfg.bashRules
      ++ [
        ["sed -i*" "deny"]
        ["sed --in-place*" "deny"]
        ["perl -i*" "deny"]
        ["perl -pi*" "deny"]
        ["tee *" "deny"]
        ["*>*" "ask"]
      ]
    );

  buildPermissions = rules "edit" ([["*" "ask"]] ++ tmpRules);

  researcherPermissions = [
    (rule "edit" "*" "deny")
    (rule "shell" "*" "deny")
    (rule "subagent" "*" "deny")
  ];

  overlay = pkgs.writeText "opencode-overlay.json" (builtins.toJSON {
    model = ref (role "default");
    agents.title.model = ref (role "title");
    providers.openrouter.models = providerModelsAt profiles.default;
    inherit permissions;
  });

  # ── Agents and commands ───────────────────────────────────────────
  prompt = path:
    assert lib.assertMsg (builtins.isPath path || lib.hasPrefix "/" path)
    "programs.opencode: expected a prompt file path, got text. Pass the path, not builtins.readFile of it."; let
      text = builtins.readFile path;
    in
      assert lib.assertMsg (!lib.hasPrefix "---" text)
      "${toString path}: remove the frontmatter; Nix generates it."; text;

  p = rel: cfg.promptsDir + "/${rel}";

  mkAgent = {
    body,
    description,
    mode,
    model ? null,
    permissions,
  }:
    pkgs.writeText "agent.md" (
      "---\n"
      + lib.concatStringsSep "\n" (
        [
          "description: ${builtins.toJSON description}"
          "mode: ${mode}"
        ]
        ++ lib.optional (model != null) "model: ${builtins.toJSON (ref model)}"
        ++ ["permissions: ${builtins.toJSON permissions}"]
      )
      + "\n---\n\n"
      + prompt body
    );

  mkCommand = {
    agent,
    description,
    body,
  }:
    pkgs.writeText "command.md" (
      "---\ndescription: ${builtins.toJSON description}\nagent: ${agent}\n---\n\n" + prompt body
    );

  configDir = pkgs.linkFarm "opencode-config" {
    "agents/plan.md" = mkAgent {
      body = p "agents/plan.md";
      mode = "primary";
      permissions = planPermissions;
      description = "Analysis and planning. Reads and reasons; never modifies files.";
    };
    "agents/build.md" = mkAgent {
      body = p "agents/build.md";
      mode = "primary";
      permissions = buildPermissions;
      description = "Implements an approved plan. Edits, builds, runs tests.";
    };
    "agents/researcher.md" = mkAgent {
      body = p "agents/researcher.md";
      mode = "subagent";
      model =
        if cfg.roles.researcher == null
        then null
        else role "researcher";
      permissions = researcherPermissions;
      description = "Read-only survey of code or documentation. Returns a condensed report.";
    };

    "commands/implement.md" = mkCommand {
      agent = "build";
      body = p "commands/implement.md";
      description = "Hand the approved plan to the build agent";
    };
  };

  toolsPath = lib.makeBinPath (cfg.tools ++ cfg.extraTools);

  # The shared background server keeps the environment of the client that started it,
  # so a new generation stops it; the next launch starts one with this wrapper's env.
  generation = pkgs.writeText "opencode-generation" (lib.concatStringsSep "\n" [
    "${cfg.package}"
    "${overlay}"
    "${configDir}"
    toolsPath
    "${pkgs.rustPlatform.rustLibSrc}"
  ]);

  # Runs per launch, per user: links always point at the current generation.
  linkScript = ''
    cfg="''${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
    mkdir -p "$cfg"
    ln -sfnT ${configDir}/agents "$cfg/agents"
    ln -sfnT ${configDir}/commands "$cfg/commands"
    state="''${XDG_STATE_HOME:-$HOME/.local/state}/opencode"
    if [ "$(cat "$state/nix-generation" 2>/dev/null)" != ${generation} ]; then
      ${lib.getExe cfg.package} service stop >/dev/null 2>&1 || true
      mkdir -p "$state"
      echo ${generation} > "$state/nix-generation"
    fi
  '';

  wrapped = pkgs.symlinkJoin {
    name = "opencode-${cfg.package.version}";
    paths = [cfg.package profileCmd];
    nativeBuildInputs = [pkgs.makeWrapper];
    postBuild = ''
      wrapProgram $out/bin/opencode \
        --suffix PATH : ${toolsPath} \
        --set OPENCODE_CONFIG ${overlay} \
        --set-default RUST_SRC_PATH ${pkgs.rustPlatform.rustLibSrc} \
        --run ${lib.escapeShellArg linkScript}
    '';
  };
in {
  options.programs.opencode = {
    package = mkPackageOption pkgs "opencode" {};

    finalPackage = mkOption {
      type = types.package;
      readOnly = true;
      description = "Wrapped opencode plus opencode-profile. Use for per-user installs.";
    };
    installSystemWide = mkOption {
      type = types.bool;
      default = true;
      description = "Add finalPackage to environment.systemPackages.";
    };

    catalog = mkOption {
      type = types.attrsOf modelType;
      description = "Models by short name. Defaults merge; override single fields, e.g. catalog.glm.context.";
    };
    roles = lib.mapAttrs (r: d:
      mkOption {
        type =
          if r == "researcher"
          then types.nullOr types.str
          else types.str;
        default = d;
        description =
          if r == "researcher"
          then "Catalog key for the researcher subagent, or null to inherit the parent session's model (OpenCode's default for subagents). Pinned cheap by default so delegated reading does not follow an expensive primary model."
          else "Catalog key for the ${r} role.";
      }) {
      default = "kimi"; # model of new sessions; switch per session with /models
      researcher = "deepseek";
      title = "deepseek";
    };
    outputCap = mkOption {
      type = types.ints.positive;
      default = 128000;
      description = "limit.output for every model (smallest max_completion_tokens in use).";
    };

    tools = mkOption {
      type = types.listOf types.package;
      default = defaultTools;
      defaultText = lib.literalMD "Formatters, linters and language-server CLIs for C/C++, CMake, Rust, Python, R, Bash, Lua, web, Nix, YAML, TOML";
      description = "Appended to OpenCode's PATH (dev-shell tools win).";
    };
    extraTools = mkOption {
      type = types.listOf types.package;
      default = [];
    };

    promptsDir = mkOption {
      type = types.path;
      default = ./prompts;
      defaultText = lib.literalExpression "./prompts";
      description = "Contains agents/{plan,build,researcher}.md and commands/implement.md, prose only.";
    };

    bashRules = mkOption {
      type = types.listOf (types.addCheck (types.listOf types.str) (l: builtins.length l == 2));
      description = ''
        Ordered [pattern action] pairs; last match wins. Your definitions go after
        the defaults and before the secret guards. lib.mkForce replaces everything.
      '';
    };
    readOnlyBash = mkOption {
      type = types.listOf types.str;
      default = [
        "git status*"
        "git diff*"
        "git log*"
        "git show*"
        "git blame*"
        "git grep *"
        "git ls-files*"
        "git rev-parse*"
        "rg *"
        "grep *"
        "fd *"
        "find *"
        "ls"
        "ls *"
        "tree*"
        "cat *"
        "head *"
        "tail *"
        "wc *"
        "file *"
        "stat *"
        "mkdir ~/.opencode/plan*" # writing the plan directory itself
        "mkdir -p ~/.opencode/plan*"
      ];
      description = "Commands plan may run without asking.";
    };
  };

  config = {
    programs.opencode = {
      # mkDefault on every leaf, so single fields can be overridden.
      catalog = lib.mapAttrsRecursive (_: lib.mkDefault) defaultCatalog;
      bashRules = lib.mkMerge [(lib.mkBefore defaultBashRules) (lib.mkAfter secretGuards)];
      finalPackage = wrapped;
    };

    assertions = [
      {
        assertion = lib.versionAtLeast cfg.package.version "2.3.0" && lib.versionOlder cfg.package.version "3";
        message = "programs.opencode: requires OpenCode >=2.3.0 <3 (native V2 configuration).";
      }
      {
        assertion = lib.all (k: cfg.catalog ? ${k}) (lib.filter (k: k != null) (lib.attrValues cfg.roles));
        message = "programs.opencode.roles: every role must name a catalog key (${lib.concatStringsSep ", " (lib.attrNames cfg.catalog)}); only researcher may be null.";
      }
      {
        assertion = lib.lists.allUnique (map (m: m.id) (lib.attrValues cfg.catalog));
        message = "programs.opencode.catalog: two entries share a model id.";
      }
      {
        assertion = lib.all (m: m.context <= m.maxContext) (lib.attrValues cfg.catalog);
        message = "programs.opencode.catalog: context must not exceed maxContext.";
      }
    ];

    environment.systemPackages = lib.optional cfg.installSystemWide cfg.finalPackage;
  };
}
