#!/bin/zsh
set -eu
cd "$(dirname "$0")"
mkdir -p .build/cache
swiftc -module-cache-path .build/cache Sources/{Model,Vault,Layout,Options}.swift Tests/Core.swift -o .build/tests
.build/tests
swiftc -module-cache-path .build/cache Sources/{Model,Vault,Layout,Options,Store,Filing,Documents}.swift Tests/Lifecycle.swift -o .build/lifecycle
.build/lifecycle
swiftc -module-cache-path .build/cache Sources/{Model,Vault,Layout,Options}.swift Tests/Design.swift -o .build/design-tests
.build/design-tests
