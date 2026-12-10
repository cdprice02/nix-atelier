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
  toolList =
    why: packages:
    let
      described = lib.filter (p: p ? meta.description || why ? ${p.pname or p.name}) packages;
      byName = lib.groupBy (p: p.pname or p.name) described;
    in
    map lib.head (lib.attrValues byName);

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

  # packages: realized package derivations; why: package name -> one line.
  toolsMd =
    { packages, why }:
    let
      installed = map (p: p.pname or p.name) packages;
      stale = lib.subtractLists installed (lib.attrNames why);
    in
    lib.throwIf (stale != [ ]) "lib/tool-why.nix names packages no Config installs: ${toString stale}"
      (normalize ''
        # Tool reference

        Generated from each installed package's `meta.description` and
        `meta.homepage`, across every Config this repo builds. Some tools are
        only installed on some tiers, platforms or features.

        ${lib.concatStringsSep "\n" (map (toolEntry why) (toolList why packages))}
      '');
}
