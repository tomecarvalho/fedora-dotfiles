#!/usr/bin/env bash

# Package this directory as a VS Code extension and install it.
# Re-run after editing the theme files, then reload VS Code.

set -euo pipefail

prefix="[adwaita_code_vscode]"
theme_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for bin in code jq zip; do
  command -v "$bin" &>/dev/null || {
    echo "$prefix $bin is not installed" >&2
    exit 1
  }
done

build_dir="$(mktemp -d)"
trap 'rm -rf "$build_dir"' EXIT

mkdir "$build_dir/extension"
cp -r "$theme_dir/package.json" "$theme_dir/themes" "$build_dir/extension/"

name="$(jq -r .name "$theme_dir/package.json")"
publisher="$(jq -r .publisher "$theme_dir/package.json")"
version="$(jq -r .version "$theme_dir/package.json")"

cat >"$build_dir/[Content_Types].xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension=".json" ContentType="application/json"/>
  <Default Extension=".vsixmanifest" ContentType="text/xml"/>
</Types>
EOF

cat >"$build_dir/extension.vsixmanifest" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">
  <Metadata>
    <Identity Language="en-US" Id="$name" Version="$version" Publisher="$publisher"/>
    <DisplayName>Adwaita Code</DisplayName>
    <Description>libadwaita greys with VS Code's default syntax highlighting</Description>
  </Metadata>
  <Installation>
    <InstallationTarget Id="Microsoft.VisualStudio.Code"/>
  </Installation>
  <Dependencies/>
  <Assets>
    <Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/>
  </Assets>
</PackageManifest>
EOF

(cd "$build_dir" && zip -qr "$name.vsix" extension extension.vsixmanifest "[Content_Types].xml")
code --install-extension "$build_dir/$name.vsix" --force
