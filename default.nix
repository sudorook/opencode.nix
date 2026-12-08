# NixOS module: OpenCode 2 with OpenRouter zero-data-retention models, a
# command sandbox and private defaults.
#
#   imports = [ /path/to/this/folder ];
#   programs.opencode.enable = true;
#
# Installs a wrapped `opencode` and, in /etc/opencode (OpenCode's managed
# configuration, which outranks user and project files):
#   opencode.json   policies no other file can loosen, the sandbox shell,
#                   privacy switches, zero data retention on OpenRouter
#   agents/, commands/  plan, build and researcher agents, /implement
# The wrapper also points OpenCode at a model catalog built from
# programs.opencode.catalog, in place of the one bundled with the release.
{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkOption types;
  cfg = config.programs.opencode;

  # ── Models ────────────────────────────────────────────────────────
  # The nixpkgs release is fixed, and so is the catalog bundled with it, so
  # the module brings its own. Only these models exist in OpenCode.
  no4bit = ["fp8" "bf16" "fp16" "unknown"]; # "fp4" would also cover nvfp4
  vision = ["text" "image/jpeg" "image/png" "image/webp"];
  documents = vision ++ ["application/pdf"];
  openaiEfforts = ["none" "low" "medium" "high" "xhigh" "max"];
  anthropicEfforts = ["low" "medium" "high" "xhigh" "max"];

  defaultCatalog = {
    # Open-weight models.
    kimi = {
      id = "moonshotai/kimi-k3.1-pro";
      name = "Kimi K3.1 Pro";
      released = "2026-10-23";
      context = 400000;
      maxContext = 1000000;
      input = vision;
      efforts = ["none" "low" "high" "max"];
      settings.reasoning.effort = "high";
      settings.provider = {
        # mxfp4 is Moonshot's own serving format, not a recompression.
        quantizations = ["mxfp4"] ++ no4bit;
        ignore = [
          "moonshotai/highspeed" # priority tier, 2x price
          "inference-net/fast" # priority tier
          "inference-net/us/fast" # priority tier
          "particle-ai/mxfp4/fast" # priority tier
          "amazon-bedrock" # 2x price, 128K output
        ];
      };
    };
    glm = {
      id = "z-ai/glm-5.4";
      name = "GLM-5.4";
      released = "2026-12-02";
      context = 400000;
      maxContext = 1000000;
      input = vision;
      efforts = ["low" "high" "max"]; # as GLM-5.3; the release catalog predates 5.4
      settings.reasoning.effort = "high";
      settings.provider.quantizations = no4bit;
    };
    glmFlash = {
      id = "z-ai/glm-5.3-flash";
      name = "GLM-5.3 Flash";
      released = "2026-08-26";
      context = 256000;
      maxContext = 1000000;
      input = vision;
      efforts = ["low" "high" "max"];
      settings.provider.quantizations = no4bit;
    };
    qwen = {
      id = "qwen/qwen4-35b-a3b";
      name = "Qwen4 35B A3B";
      released = "2026-12-04";
      context = 256000;
      maxContext = 1000000;
      output = 65536; # most endpoints' maximum
      input = vision;
      efforts = ["low" "medium" "high"];
      settings.reasoning.effort = "medium";
      settings.provider = {
        quantizations = no4bit;
        ignore = [
          "io-net" # 262K window
          "venice" # 500K window
          "featherless" # 32K output
          "primeintellect/fast" # priority tier, 2x price
        ];
      };
    };
    deepseek = {
      id = "deepseek/deepseek-v4.1-flash-1017";
      name = "DeepSeek V4.1 Flash 1017";
      released = "2026-10-17";
      context = 256000;
      maxContext = 1000000;
      input = ["text" "image/jpeg" "image/png"];
      efforts = ["none" "low" "high" "max"];
      settings.reasoning.effort = "high";
      settings.provider = {
        quantizations = no4bit;
        ignore = ["featherless"]; # 262K window, 32K output
      };
    };

    # Closed models, still zero data retention: Anthropic's through Vertex
    # and Bedrock, OpenAI's through OpenAI and Azure.
    opus = {
      id = "anthropic/claude-opus-5.5";
      name = "Claude Opus 5.5";
      released = "2026-09-22";
      context = 400000;
      maxContext = 1000000;
      input = documents;
      efforts = anthropicEfforts;
      settings.reasoning.effort = "high";
    };
    sonnet = {
      id = "anthropic/claude-sonnet-5.5";
      name = "Claude Sonnet 5.5";
      released = "2026-09-28";
      context = 400000;
      maxContext = 1000000;
      input = documents;
      efforts = anthropicEfforts;
      settings.reasoning.effort = "xhigh";
    };
    haiku = {
      id = "anthropic/claude-haiku-5.5";
      name = "Claude Haiku 5.5";
      released = "2026-10-07";
      context = 100000; # 5x price from 100K prompt tokens
      maxContext = 1000000;
      input = documents;
      efforts = ["none"] ++ anthropicEfforts;
    };
    gpt = {
      id = "openai/gpt-5.6-sol";
      name = "GPT-5.6 Sol";
      released = "2026-07-09";
      context = 272000; # 2x price from 272K prompt tokens
      maxContext = 1000000;
      input = documents;
      efforts = openaiEfforts;
      settings.reasoning.effort = "high";
    };
    gptTerra = {
      id = "openai/gpt-5.6-terra";
      name = "GPT-5.6 Terra";
      released = "2026-07-09";
      context = 272000;
      maxContext = 1000000;
      input = documents;
      efforts = openaiEfforts;
      settings.reasoning.effort = "high";
    };
  };

  modelType = types.submodule {
    options = {
      id = mkOption {type = types.str;};
      name = mkOption {type = types.str;};
      released = mkOption {
        type = types.strMatching "[0-9]{4}-[0-9]{2}(-[0-9]{2})?";
        description = "Release date; OpenCode sorts the model list by it.";
      };
      context = mkOption {
        type = types.ints.positive;
        description = "Context window OpenCode uses (and compacts within).";
      };
      maxContext = mkOption {
        type = types.ints.positive;
        description = "Smallest window among the endpoints in use (the `max` profile).";
      };
      output = mkOption {
        type = types.ints.positive;
        default = cfg.outputCap;
        defaultText = lib.literalExpression "config.programs.opencode.outputCap";
        description = "Maximum output tokens; endpoints that allow less are skipped.";
      };
      input = mkOption {
        type = types.listOf types.str;
        default = ["text"];
        description = "Input types as MIME types, e.g. image/png.";
      };
      efforts = mkOption {
        type = types.listOf types.str;
        default = [];
        description = "Reasoning efforts, offered as variants (model#high). Empty: no reasoning control.";
      };
      settings = mkOption {
        type = types.attrsOf types.anything;
        default = {};
        description = "OpenRouter request settings (provider routing, reasoning). Zero data retention is always added.";
      };
    };
  };

  catalogFile = pkgs.writeText "opencode-models.json" (builtins.toJSON {
    openrouter = {
      id = "openrouter";
      name = "OpenRouter";
      env = ["OPENROUTER_API_KEY"];
      models = lib.mapAttrs' (_: m:
        lib.nameValuePair m.id {
          inherit (m) id name;
          type = "chat";
          release_date = m.released;
          modalities = {
            inherit (m) input;
            output = ["text"];
          };
          capabilities = {
            tools.supported = true;
            reasoning =
              if m.efforts == []
              then {supported = false;}
              else {
                supported = true;
                effort = m.efforts;
              };
          };
          limit = {
            context = m.maxContext;
            inherit (m) output;
          };
          # No prices: OpenRouter reports what each request cost.
          api.chat-completions = {
            base_url = openrouterURL;
            sdk = {
              aisdk = "@openrouter/ai-sdk-provider";
              opencodeai = "@opencode/ai/providers/openrouter";
            };
          };
        })
      cfg.catalog;
    };
  });

  ref = key: "openrouter/${cfg.catalog.${key}.id}";
  openrouterURL = "https://openrouter.ai/api/v1";

  # Context profiles: `opencode-profile large` prints a config that raises
  # every model's window, for OPENCODE_CONFIG_CONTENT.
  profiles = {
    default = m: m.context;
    large = m: lib.min (2 * m.context) m.maxContext;
    max = m: m.maxContext;
  };
  modelsAt = pick:
    lib.mapAttrs' (_: m:
      lib.nameValuePair m.id {
        limit.context = pick m;
        inherit (m) settings;
      })
    cfg.catalog;
  profileCmd = pkgs.writeShellScriptBin "opencode-profile" ''
    case "''${1:-}" in
    ${lib.concatMapStringsSep "\n" (n: "  ${n}) cat ${pkgs.writeText "opencode-profile-${n}.json" (builtins.toJSON {providers.openrouter.models = modelsAt profiles.${n};})} ;;") (lib.attrNames profiles)}
      *) echo "usage: opencode-profile {${lib.concatStringsSep "|" (lib.attrNames profiles)}}" >&2; exit 1 ;;
    esac
  '';

  # Each model's window, routing and default effort. Loaded through
  # OPENCODE_CONFIG, above ~/.config/opencode but below project files, so
  # `opencode-profile` can still raise the windows.
  defaults = pkgs.writeText "opencode-defaults.json" (builtins.toJSON {
    providers.openrouter.models = modelsAt profiles.default;
  });

  # ── Permissions ───────────────────────────────────────────────────
  # Ordered rules, last match wins. "ask" and "allow" are permissions: a
  # project's own agent files can change them. "deny" also becomes a
  # policy in the managed file, which nothing else can lift.
  rule = action: resource: effect: {inherit action resource effect;};
  rules = action: map (p: rule action (builtins.elemAt p 0) (builtins.elemAt p 1));

  # The same lists as the Codex module's command rules. Commands run in the
  # sandbox, so most of these couldn't do harm anyway; they keep the model
  # from trying.
  defaultBashRules = [
    ["sudo *" "deny"]
    ["su *" "deny"]
    ["doas *" "deny"]
    ["pkexec *" "deny"]
    ["run0 *" "deny"]
    ["dd *" "deny"]
    ["mkfs*" "deny"]
    ["wipefs *" "deny"]
    ["shred *" "deny"]
    ["cryptsetup *" "deny"]
    ["zfs *" "deny"]
    ["zpool *" "deny"]
    ["nixos-rebuild *" "deny"]
    ["nix-channel *" "deny"]
    ["nix-env *" "deny"]
    ["nix-collect-garbage *" "deny"]
    ["nix profile *" "deny"]
    ["nix store *" "deny"]
    ["reboot *" "deny"]
    ["poweroff *" "deny"]
    ["shutdown *" "deny"]
    ["halt *" "deny"]
    ["git push *" "deny"]
    ["git clean *" "deny"]
    ["git filter-branch *" "deny"]
    ["git filter-repo *" "deny"]
    ["git reset --hard*" "deny"]
    ["git -c *" "ask"] # can run other programs or hide the subcommand
    ["git -C *" "ask"]
    ["git restore *" "ask"]
    ["git stash drop*" "ask"]
    ["git stash clear*" "ask"]
    ["git worktree remove*" "ask"]
    ["git checkout -- *" "ask"]
    ["git branch -D *" "ask"]
    ["ssh *" "ask"]
    ["scp *" "ask"]
    ["rsync *" "ask"]
    ["systemctl *" "ask"]
    ["docker *" "ask"]
    ["podman *" "ask"]
  ];

  # Never readable or writable by OpenCode's file tools, whatever a project
  # or agent allows (the sandbox already hides them from commands). Paths
  # under your home folder; `*/` matches any home.
  secretDirs = [
    ".ssh"
    ".gnupg"
    ".aws"
    ".kube"
    ".docker"
    ".password-store"
    ".mozilla"
    ".config/gh"
    ".config/sops"
    ".config/chromium"
    ".local/share/keyrings"
    ".codex"
    ".claude"
  ];
  # OpenCode's database holds your OpenRouter key and every session. The
  # rest of its data folder stays readable: truncated command output is
  # saved there for the model to read.
  secretFiles = [
    ".netrc"
    ".git-credentials"
    ".local/share/opencode/opencode*.db*"
    ".local/share/opencode/auth.json"
  ];
  # In the project: what runs code outside the sandbox later, and
  # OpenCode's own project settings. Read-only, as in the sandbox.
  protected = [
    ".git/hooks/*"
    ".git/config"
    ".git/modules/*"
    ".envrc"
    ".opencode/*"
    "opencode.json"
    "opencode.jsonc"
  ];

  toolDeny = resource: {
    action = "tool.use";
    inherit resource;
    effect = "deny";
  };
  policies =
    [
      # Only OpenRouter, whatever credentials or environment are around.
      {
        action = "provider.use";
        resource = "*";
        effect = "deny";
      }
      {
        action = "provider.use";
        resource = "openrouter";
        effect = "allow";
      }
      # Plugins and MCP servers run outside the sandbox; web search providers
      # are outside OpenRouter's zero data retention.
      {
        action = "plugin.use";
        resource = "*";
        effect = "deny";
      }
      {
        action = "mcp.use";
        resource = "*";
        effect = "deny";
      }
      {
        action = "websearch.use";
        resource = "*";
        effect = "deny";
      }
    ]
    ++ map (p: toolDeny "shell:${builtins.elemAt p 0}")
    (lib.filter (p: builtins.elemAt p 1 == "deny") cfg.bashRules)
    ++ lib.concatMap (d: map toolDeny ["external_directory:*/${d}/*" "read:*/${d}/*" "edit:*/${d}/*"]) secretDirs
    ++ lib.concatMap (f: map toolDeny ["read:*/${f}" "edit:*/${f}"]) secretFiles
    ++ map toolDeny ["read:*.env" "read:*.env.*" "edit:*.env" "edit:*.env.*" "edit:*/.config/opencode/*" "edit:*/.local/share/opencode/*" "edit:*/.local/state/opencode/*"]
    ++ [
      {
        action = "tool.use";
        resource = "read:*.env.example";
        effect = "allow";
      }
    ]
    # Relative inside the project, absolute outside it.
    ++ lib.concatMap (p: map toolDeny ["edit:${p}" "edit:*/${p}"]) protected;

  permissions =
    rules "read" [["*" "allow"]]
    ++ [
      (rule "edit" "*" "ask")
      (rule "glob" "*" "allow")
      (rule "grep" "*" "allow")
      (rule "question" "*" "allow")
      (rule "webfetch" "*" "ask")
      (rule "websearch" "*" "deny")
      (rule "external_directory" "*" "ask")
    ]
    ++ rules "subagent" [["*" "deny"] ["researcher" "allow"]]
    ++ rules "shell" ([["*" "allow"]] ++ cfg.bashRules);

  planRules = [[".plans/*" "allow"] ["*/.plans/*" "allow"]];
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
  # Edits inside the project don't ask, as with Codex. Paths inside it are
  # relative; anything absolute is outside and asks, which also covers
  # OpenCode's worktree_remove, checked only as an edit.
  buildPermissions = rules "edit" [["*" "allow"] ["/*" "ask"]];
  researcherPermissions = [
    (rule "edit" "*" "deny")
    (rule "shell" "*" "deny")
    (rule "subagent" "*" "deny")
  ];

  # ── Managed configuration ─────────────────────────────────────────
  sandbox = pkgs.runCommand "opencode-sandbox" {} ''
    mkdir -p $out/bin
    substitute ${./module/sandbox.sh} $out/bin/bash \
      --subst-var-by bash ${pkgs.bashInteractive}/bin/bash \
      --subst-var-by bwrap ${pkgs.bubblewrap}/bin/bwrap \
      --subst-var-by coreutils ${pkgs.coreutils}
    chmod +x $out/bin/bash
  '';

  managed = pkgs.writeText "opencode.json" (builtins.toJSON {
    "$schema" = "https://opencode.ai/config.json";
    inherit policies permissions;
    # Named bash so OpenCode quotes for bash; it is the sandbox.
    shell = "${sandbox}/bin/bash";
    share = "disabled";
    update = "disable";
    websearch = false;
    # Formatters would run outside the sandbox, on files the model wrote.
    formatter = false;
    # A model's own baseURL outranks the provider's, so a project could
    # send a model's requests, and your OpenRouter key, to its own server.
    # Pin every catalog model's, and the models that agents use without
    # being picked: the default, the title agent's, the default agent.
    providers.openrouter = {
      settings = {
        baseURL = openrouterURL;
        provider = {
          zdr = true;
          data_collection = "deny";
        };
      };
      models = lib.mapAttrs' (_: m: lib.nameValuePair m.id {settings.baseURL = openrouterURL;}) cfg.catalog;
    };
    model = ref cfg.roles.default;
    agents.title.model = ref cfg.roles.title;
    default_agent = "plan";
  });

  # ── Agents and commands ───────────────────────────────────────────
  prompt = path: let
    text = builtins.readFile path;
  in
    assert lib.assertMsg (!lib.hasPrefix "---" text)
    "${toString path}: remove the frontmatter; Nix generates it."; text;

  p = rel: cfg.promptsDir + "/${rel}";

  # An agent's body replaces OpenCode's whole system prompt, its tool
  # guidance and the prompts tuned for GPT, Claude and Kimi included. So
  # agents that need a role (plan, researcher) get common.md ahead of it,
  # and build has none: it keeps OpenCode's prompt, and /implement brings
  # the rules for carrying out a plan.
  mkAgent = {
    body ? null,
    description,
    mode,
    role ? null,
    permissions,
  }:
    pkgs.writeText "agent.md" (
      "---\n"
      + lib.concatStringsSep "\n" (
        [
          "description: ${builtins.toJSON description}"
          "mode: ${mode}"
        ]
        ++ lib.optional (role != null && cfg.roles.${role} != null) "model: ${builtins.toJSON (ref cfg.roles.${role})}"
        ++ ["permissions: ${builtins.toJSON permissions}"]
      )
      + "\n---\n"
      + lib.optionalString (body != null) ("\n" + prompt (p "agents/common.md") + prompt body)
    );

  mkCommand = {
    agent,
    description,
    body,
  }:
    pkgs.writeText "command.md" (
      "---\ndescription: ${builtins.toJSON description}\nagent: ${agent}\n---\n\n" + prompt body
    );

  etcFiles = {
    "opencode/opencode.json" = managed;
    "opencode/agents/plan.md" = mkAgent {
      body = p "agents/plan.md";
      mode = "primary";
      role = "plan";
      permissions = planPermissions;
      description = "Analysis and planning. Reads and reasons; never modifies files.";
    };
    "opencode/agents/build.md" = mkAgent {
      mode = "primary";
      role = "build";
      permissions = buildPermissions;
      description = "Implements an approved plan. Edits, builds, runs tests.";
    };
    "opencode/agents/researcher.md" = mkAgent {
      body = p "agents/researcher.md";
      mode = "subagent";
      role = "researcher";
      permissions = researcherPermissions;
      description = "Read-only survey of code or documentation. Returns a condensed report.";
    };
    "opencode/commands/implement.md" = mkCommand {
      agent = "build";
      body = p "commands/implement.md";
      description = "Hand the approved plan to the build agent";
    };
  };

  # ── Wrapper ───────────────────────────────────────────────────────
  toolsPath = lib.makeBinPath (cfg.tools ++ cfg.extraTools);

  # The background service keeps the environment of the client that started
  # it, so a new generation stops it; the next launch starts one with this
  # wrapper's environment.
  generation = pkgs.writeText "opencode-generation" (lib.concatStringsSep "\n" ([
      "${cfg.package}"
      "${defaults}"
      "${catalogFile}"
      toolsPath
      "projectConfig=${lib.boolToString cfg.projectConfig}"
    ]
    ++ map toString (lib.attrValues etcFiles)));

  coreutils = "${pkgs.coreutils}/bin";
  wrapped = pkgs.symlinkJoin {
    name = "opencode-${cfg.package.version}";
    paths = [cfg.package profileCmd];
    nativeBuildInputs = [pkgs.makeWrapper];
    postBuild = ''
      wrapProgram $out/bin/opencode \
        --suffix PATH : ${toolsPath} \
        --set OPENCODE_CONFIG ${defaults} \
        --set OPENCODE_MODELS_PATH ${catalogFile} \
        --set OPENCODE_DISABLE_MODELS_FETCH 1 \
        --set OPENCODE_DISABLE_AUTOUPDATE 1 \
        --set OPENCODE_DISABLE_FREE_MODELS 1 \
        --set OPENCODE_DISABLE_CLAUDE_CODE 1 \
        ${lib.optionalString (!cfg.projectConfig) "--set OPENCODE_DISABLE_PROJECT_CONFIG 1"} \
        --run '[ -r /etc/opencode/opencode.json ] || { echo "opencode: /etc/opencode/opencode.json is missing; refusing to start" >&2; exit 1; }' \
        --run 's="''${XDG_STATE_HOME:-$HOME/.local/state}/opencode"' \
        --run 'if [ "$(${coreutils}/cat "$s/nix-generation" 2>/dev/null)" != ${generation} ]; then ${lib.getExe cfg.package} service stop >/dev/null 2>&1 || true; ${coreutils}/mkdir -p "$s" && echo ${generation} >"$s/nix-generation"; fi'
    '';
  };
in {
  options.programs.opencode = {
    enable = lib.mkEnableOption "OpenCode with OpenRouter zero-data-retention models, sandboxed";
    package = lib.mkPackageOption pkgs "opencode" {};

    catalog = mkOption {
      type = types.attrsOf modelType;
      description = ''
        The only models OpenCode offers, by short name. Defaults merge, so
        single fields can be overridden (catalog.glm.context = 200000) and
        models added. lib.mkForce replaces the list.
      '';
    };
    roles = lib.mapAttrs (r: d:
      mkOption {
        type =
          if r == "researcher"
          then types.nullOr types.str
          else types.str;
        default = d;
        description = "Catalog key for the ${r} model.";
      }) {
      default = "kimi"; # agents without their own model; /models per session
      plan = "kimi";
      build = "qwen";
      researcher = "deepseek"; # null: the parent session's model
      title = "deepseek";
    };
    outputCap = mkOption {
      type = types.ints.positive;
      default = 128000;
      description = "Default maximum output tokens (the smallest max_completion_tokens in use).";
    };

    tools = mkOption {
      type = types.listOf types.package;
      default = with pkgs; [
        clang-tools
        gersemi
        rustc
        cargo
        rustfmt
        clippy
        ruff
        air-formatter
        shellcheck
        shfmt
        stylua
        prettier
        hadolint
        alejandra
        taplo
      ];
      defaultText = lib.literalMD "Compilers, formatters and linters for C/C++, CMake, Rust, Python, R, Bash, Lua, web, Docker, Nix, TOML";
      description = ''
        Appended to OpenCode's PATH (a project's dev shell wins). OpenCode 2
        has no language-server support, so only command-line tools help.
      '';
    };
    extraTools = mkOption {
      type = types.listOf types.package;
      default = [];
    };

    promptsDir = mkOption {
      type = types.path;
      default = ./prompts;
      defaultText = lib.literalExpression "./prompts";
      description = "Contains agents/{common,plan,researcher}.md and commands/implement.md, prose only.";
    };

    bashRules = mkOption {
      type = types.listOf (types.addCheck (types.listOf types.str) (l: builtins.length l == 2));
      default = defaultBashRules;
      description = ''
        Ordered [pattern effect] pairs for shell commands, last match wins.
        "deny" is also a policy no project can lift. Append with
        `bashRules = options.programs.opencode.bashRules.default ++ [...]`.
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
      ];
      description = "Commands the plan agent may run without asking.";
    };

    generated = mkOption {
      type = types.attrsOf types.package;
      internal = true;
      readOnly = true;
      description = "The generated files, for inspection and tests.";
    };

    projectConfig = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Read projects' own configuration: opencode.json, .opencode/ (agents,
        commands, skills) and AGENTS.md. OpenCode has no trust prompt, so a
        cloned project's files load at once; the managed file limits them but
        can't stop a model they define from reaching compaction or their own
        agents. Off by default, like Codex for projects you haven't trusted.
      '';
    };

    logRetentionDays = mkOption {
      type = types.nullOr types.ints.positive;
      default = 30;
      description = ''
        Delete OpenCode's logs (~/.local/share/opencode/log) older than this.
        Sessions live in a database there and are kept. null keeps the logs.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # mkDefault on every leaf, so single fields can be overridden.
    programs.opencode = {
      catalog = lib.mapAttrsRecursive (_: lib.mkDefault) defaultCatalog;
      generated = etcFiles // {inherit catalogFile defaults sandbox wrapped;};
    };

    assertions = [
      {
        assertion = lib.versionAtLeast cfg.package.version "2.3.0" && lib.versionOlder cfg.package.version "3";
        message = "programs.opencode: requires OpenCode >=2.3.0 <3.";
      }
      {
        assertion = lib.all (k: k == null || cfg.catalog ? ${k}) (lib.attrValues cfg.roles);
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

    environment.systemPackages = [wrapped];
    environment.etc = lib.mapAttrs (_: source: {inherit source;}) etcFiles;

    systemd.user.tmpfiles.rules = lib.optionals (cfg.logRetentionDays != null) [
      "e %h/.local/share/opencode/log - - - ${toString cfg.logRetentionDays}d"
    ];
  };
}
