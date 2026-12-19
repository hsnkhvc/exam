#!/bin/sh
# Xcode Cloud: depo klonlandıktan sonra projeyi project.yml'den üretir.
set -e
cd "$CI_PRIMARY_REPOSITORY_PATH"
brew install xcodegen
xcodegen generate
