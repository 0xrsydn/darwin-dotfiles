# Rex server config, Leaf reader integration, and Terminal Browser actions
# (browser.lua, loaded at the end of hermes.lua) for this Mac.
#
# Rex resolves keys with this Mac's server config even while a remote host's
# session is in front, so hermes-vm shortcuts live in hermes.lua (read-only
# symlink). ~/.config/rex/init.lua is kept as a writable file that loads
# hermes.lua and carries Leaf's managed block, because Leaf updates the
# `-- open:` line in init.lua and reloads Rex whenever open readers change.
{
  config,
  lib,
  pkgs,
  inputs,
  customPkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  pele = inputs.personal-clan.packages.${system}.pele;
  rexTree = inputs.personal-clan.packages.${system}.rex-tree;
  homeDir = config.home.homeDirectory;
  rex = "${homeDir}/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex";
  leaf = "${customPkgs.leaf}/bin/leaf";
  rexPathDirs = [
    "/etc/profiles/per-user/${config.home.username}/bin"
    "/run/current-system/sw/bin"
    "${homeDir}/.local/bin"
    "${homeDir}/.cargo/bin"
    "/opt/homebrew/bin"
    "/usr/local/bin"
    "/usr/bin"
    "/bin"
  ];
  leafPath = lib.concatStringsSep ":" rexPathDirs;
  syncRexInit = pkgs.writeScript "sync-rex-init" ''
    #!${pkgs.python3}/bin/python3
    import os
    import re
    import subprocess
    import sys

    config_dir = sys.argv[1]
    leaf_bin = sys.argv[2]
    rex_bin = sys.argv[3]
    leaf_path = sys.argv[4]

    init_path = os.path.join(config_dir, "rex", "init.lua")
    os.makedirs(os.path.dirname(init_path), exist_ok=True)

    header = (
        "-- Managed by Home Manager (modules/darwin/home/programs/rex).\n"
        "-- Kept writable so leaf can update its `-- open:` marker and reload Rex.\n"
        'dofile(os.getenv("HOME") .. "/.config/rex/hermes.lua")\n'
    )

    if os.path.islink(init_path):
        os.unlink(init_path)

    existing = ""
    if os.path.isfile(init_path):
        with open(init_path, "r", encoding="utf-8") as fh:
            existing = fh.read()

    begin = "-- >>> leaf >>>"
    end = "-- <<< leaf <<<"
    preserved_block = ""
    if begin in existing and end in existing:
        start = existing.index(begin)
        stop = existing.index(end, start) + len(end)
        preserved_block = "\n" + existing[start:stop] + "\n"

    with open(init_path, "w", encoding="utf-8") as fh:
        fh.write(header + preserved_block)

    if not os.access(rex_bin, os.X_OK):
        sys.exit(0)

    env = os.environ.copy()
    env["XDG_CONFIG_HOME"] = config_dir
    env["LEAF_REX"] = rex_bin

    subprocess.run([leaf_bin, "rex", "install"], env=env, check=True)

    with open(init_path, "r", encoding="utf-8") as fh:
        text = fh.read()

    escaped_path = leaf_path.replace("\\", "\\\\").replace('"', '\\"')
    updated = re.sub(
        r'(\.setup\(\{\s*bin\s*=\s*\{\s*"[^"]*"\s*\})\s*(\}\))',
        lambda m: f'{m.group(1)}, path = "{escaped_path}" {m.group(2)}',
        text,
        count=1,
    )
    if updated != text:
        with open(init_path, "w", encoding="utf-8") as fh:
            fh.write(updated)
        subprocess.run([rex_bin, "config", "check", init_path], env=env, check=True)

    subprocess.run(
        [rex_bin, "config", "reload"],
        env=env,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )
  '';
in
{
  home.packages = [
    customPkgs.leaf
    customPkgs.terminal-browser
    pele
    rexTree
  ];

  xdg.configFile."rex/hermes.lua" = {
    source = ./hermes.lua;
    force = true;
  };

  xdg.configFile."rex/browser.lua" = {
    source = ./browser.lua;
    force = true;
  };

  xdg.configFile."rex/rex_tree.lua" = {
    source = "${rexTree}/share/rex-tree/rex_tree.lua";
    force = true;
  };

  home.activation.rexConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        if [ -z "''${DRY_RUN:-}" ]; then
          ${syncRexInit} \
            ${lib.escapeShellArg config.xdg.configHome} \
            ${lib.escapeShellArg leaf} \
            ${lib.escapeShellArg rex} \
            ${lib.escapeShellArg leafPath}
          ${pkgs.python3}/bin/python3 -c '
    import json, os, sys
    path = os.path.join(sys.argv[1], "terminal-browser", "settings.json")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = {}
    if os.path.isfile(path):
        try:
            with open(path, "r", encoding="utf-8") as fh:
                loaded = json.load(fh)
            if isinstance(loaded, dict):
                data = loaded
        except Exception:
            pass
    if data.get("telemetry.crashReports") != "off":
        data["telemetry.crashReports"] = "off"
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=2)
            fh.write("\n")
    ' ${lib.escapeShellArg config.xdg.configHome}
        fi
  '';
}
