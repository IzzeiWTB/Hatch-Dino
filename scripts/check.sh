#!/usr/bin/env bash
# Portao unico de qualidade. Uso: ./scripts/check.sh [filtro de testes]
set -u
export PATH="$HOME/.aftman/bin:$PATH"
cd "$(dirname "$0")/.."

common_git_dir="$(git rev-parse --path-format=absolute --git-common-dir)"
tools_dir="$(dirname "$common_git_dir")/.tools"
mkdir -p "$tools_dir"
# Mesma versao do luau-lsp fixada em aftman.toml.
luau_lsp_version="1.70.1"
defs="$tools_dir/globalTypes-$luau_lsp_version.d.luau"
if [ ! -s "$defs" ]; then
	curl -fsSL -o "$defs" \
		"https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$luau_lsp_version/scripts/globalTypes.d.luau" ||
		{ echo "Falha ao baixar as definicoes de tipos do Roblox"; exit 1; }
fi

fail=0
step() {
	name="$1"
	shift
	echo "== $name"
	if "$@"; then
		echo "   ok"
	else
		echo "   FALHOU"
		fail=1
	fi
}

sourcemap="$tools_dir/sourcemap-$$.json"
output="$tools_dir/check-$$.rbxlx"
trap 'rm -f "$sourcemap" "$output"' EXIT

step "stylua" stylua --check src tests
step "selene" selene --no-summary src
step "sourcemap" rojo sourcemap default.project.json --output "$sourcemap"
step "tipos" luau-lsp analyze --no-strict-dm-types --platform roblox --sourcemap "$sourcemap" \
	--definitions "@roblox=$defs" src
step "testes" lune run tests/run "${1:-}"
step "build" rojo build default.project.json --output "$output"

if [ "$fail" -ne 0 ]; then
	echo "RESULTADO: FALHOU"
	exit 1
fi
echo "RESULTADO: OK"
