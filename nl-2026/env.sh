#!/usr/bin/env bash
NL_TOOLCHAINS_DIR="${NL_TOOLCHAINS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/nl-2026/toolchains}"
if [[ -d "$NL_TOOLCHAINS_DIR/bin" ]]; then
    export PATH="$NL_TOOLCHAINS_DIR/bin:$PATH"
fi
if [[ -x "$NL_TOOLCHAINS_DIR/dotnet/dotnet" ]]; then
    export DOTNET_ROOT="$NL_TOOLCHAINS_DIR/dotnet"
fi
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DOTNET_NOLOGO=1
export DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1
export ERL_FLAGS="${ERL_FLAGS:-+S 2:2 +A 2}"
if [[ -z "${JAVA_HOME:-}" && -d /usr/lib/jvm/java-17-openjdk-amd64 ]]; then
    export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
fi
