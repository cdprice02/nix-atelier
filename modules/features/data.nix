{ mkFeature, ... }:
mkFeature {
  description = "DuckDB";
  home =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.duckdb ];
    };
}
