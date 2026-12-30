#!/bin/sh
# recreate the tested local tool set without replacing a different baseline.
set -eu
cd "$(dirname "$0")/.."
drivers=false
if [ "${1-}" = --all ]; then drivers=true; shift; fi
source_dir=${1:-/code/C++/meridionalis/slang/bin/tools}
mkdir -p bin/tools
stage=$(mktemp -d bin/tools/.stage.XXXXXX)
trap 'rm -rf "$stage"' EXIT
tools='slangsc slangas slangcheck slangcheck-llvm'
manifests=SHA256SUMS
cat >"$stage/SHA256SUMS" <<'SUMS'
a0d76fb70537f6aa894242156e68a8191a101d50f19da3d14602c9fb1462e292  slangsc
5e2f3eab6f1505defced83bc6d010190ac7c77e17773e8ce55cba807e8779061  slangas
57eb14fe31ef4cc8285f427ebc944e12d6eded359fe568245e4d3bdf684a6ebe  slangcheck
b9ffc48558b42ec377a80753c3de3e1ec3d5123ab9d282027c258b84dec9550d  slangcheck-llvm
SUMS
if "$drivers"; then
    tools="$tools slang slangcc slangnc slangvm"
    manifests="$manifests DRIVERS.sha256"
    cat >"$stage/DRIVERS.sha256" <<'SUMS'
a0d76fb70537f6aa894242156e68a8191a101d50f19da3d14602c9fb1462e292  slang
00196aa2c9eb3e55d46723ec241cdd708f3c933b3a986e753d8f1c29c83155b5  slangcc
9e6929e6a58b68014139bb520a32674e59553050ec55cc4e5986501253157361  slangnc
10f65654d8ff7db0d9070dd90c6b300e9937ecbd6f282b9d2c20bcdf3ab98ac5  slangvm
SUMS
fi
for tool in $tools; do
    install -m 755 "$source_dir/$tool" "$stage/$tool"
done
(cd "$stage" && sha256sum -c $manifests)
for tool in $tools $manifests; do
    if [ -e "bin/tools/$tool" ] && ! cmp -s "bin/tools/$tool" "$stage/$tool"; then
        echo "preserve the existing bin/tools/$tool before installing a different reference" >&2
        exit 1
    fi
done
for tool in $tools $manifests; do
    if [ ! -e "bin/tools/$tool" ]; then mv "$stage/$tool" bin/tools/; fi
done
