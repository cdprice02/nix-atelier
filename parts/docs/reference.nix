# Pure-Nix generators for the two reference pages whose content is code, so
# neither can be edited by hand and drift: docs/options.md renders the
# `atelier.*` option declarations, docs/tools.md renders the metadata of the
# packages the dogfooding Configs install.
{ lib }:
let
  # `_module.*` entries are the module system's own plumbing under each
  # submodule option, not options this repo declares.
  atelierDocs =
    options:
    lib.filter (d: lib.hasPrefix "atelier." d.name && !(lib.hasInfix "._module." d.name)) (
      lib.optionAttrSetToDocList options
    );

  # Option docs render literals as `{ _type = "literalExpression"; text }`
  # and plain strings or markdown wrappers under `text`.
  textOf = v: if builtins.isAttrs v then v.text else toString v;

  # A default that is prose rather than a Nix literal can itself contain
  # backticks, which a code span cannot hold.
  field =
    label: v:
    let
      text = textOf v;
    in
    if lib.hasInfix "\n" text then
      "- ${label}:\n\n  ```nix\n${indent text}\n  ```"
    else if lib.hasInfix "`" text then
      "- ${label}: ${text}"
    else
      "- ${label}: `${text}`";
  indent =
    text: lib.concatMapStringsSep "\n" (l: if l == "" then l else "  " + l) (lib.splitString "\n" text);

  optionEntry =
    d:
    lib.concatStringsSep "\n" (
      [ "### `${d.name}`" ]
      ++ lib.optional (d ? description && d.description != null) "\n${textOf d.description}"
      ++ [ "\n- Type: ${d.type}" ]
      ++ lib.optional (d ? default) (field "Default" d.default)
      ++ lib.optional (d ? example) (field "Example" d.example)
    )
    + "\n";

  optionSection =
    {
      title,
      intro,
      options,
    }:
    ''
      ## ${title}

      ${intro}

      ${lib.concatStringsSep "\n" (map optionEntry (atelierDocs options))}
    '';

  toolEntry =
    why: p:
    let
      name = p.pname or p.name;
      homepage = p.meta.homepage or null;
      link = if builtins.isList homepage then lib.head homepage else homepage;
    in
    ''
      ### ${name}

      ${
        lib.optionalString (p ? meta.description)
          "${p.meta.description}${lib.optionalString (link != null) " [${link}](${link})"}\n"
      }${
        lib.optionalString (why ? ${name})
          "${lib.optionalString (p ? meta.description) "\n"}${why.${name}}\n"
      }'';

  # One entry per package identity. A package with neither a description nor
  # a `why` is Home Manager or Nix plumbing (session variables, mime stubs),
  # not a tool.
  isTool = why: p: p ? meta.description || why ? ${p.pname or p.name};
  identity = p: p.pname or p.name;
  toolList =
    why: packages:
    map lib.head (lib.attrValues (lib.groupBy identity (lib.filter (isTool why) packages)));

  toolSection =
    why:
    {
      title,
      intro ? null,
      packages,
      installers ? [ ],
    }:
    "## ${title}\n\n${lib.optionalString (intro != null) "${intro}\n\n"}"
    + lib.optionalString (installers != [ ]) ''
      Installed by its native installer: ${lib.concatMapStringsSep ", " (b: "`${b}`") installers}

    ''
    + lib.concatMapStrings (p: "${toolEntry why p}\n") (toolList why packages);

  # Collapse trailing blank lines down to exactly one final newline.
  normalize =
    s:
    let
      trim = lines: if lines != [ ] && lib.last lines == "" then trim (lib.init lines) else lines;
    in
    lib.concatStringsSep "\n" (trim (lib.splitString "\n" s)) + "\n";
in
{
  # sets: [ { title, intro, options } ], one section each.
  optionsMd =
    sets:
    normalize ''
      # Options reference

      Generated from the option declarations: run `just docs` after changing
      a description, type or default.

      ${lib.concatStringsSep "\n" (map optionSection sets)}
    '';

  # sections: [ { title, intro?, packages, installers? } ], one `##` section each, where
  # `packages` are the realized derivations that section is responsible for and
  # `installers` the binaries its native installers provide.
  # installed: every package the dogfooding Configs install; why: package
  # name -> one line. A tool in `installed` that no section lists, or a `why`
  # key no section lists, fails generation, so every entry is attributed.
  toolsMd =
    {
      sections,
      installed,
      why,
    }:
    let
      attributed = lib.unique (lib.concatMap (s: map identity s.packages) sections);
      installedTools = lib.unique (map identity (lib.filter (isTool why) installed));
      orphaned = lib.subtractLists attributed installedTools;
      stale = lib.subtractLists attributed (lib.attrNames why);
    in
    lib.throwIf (stale != [ ])
      "parts/docs/tool-why.nix names packages no feature or core installs: ${toString stale}"
      (
        lib.throwIf (orphaned != [ ])
          "packages installed by a Config but reachable from no feature or core: ${toString orphaned}"
          (normalize ''
            # Tool reference

            Generated from each installed package's `meta.description` and
            `meta.homepage`, grouped by what installs it: the always-on base,
            each feature, and the desktop. A package a feature shares with the
            base is listed under the base only.

            ${lib.concatMapStrings (toolSection why) sections}
          '')
      );
}
