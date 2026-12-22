# Same checks as the CI. Run `make ci` before pushing.
# Document a target with `## <description>` on its line to list it in `make help`.

.PHONY: help ci format analyze test android-test check-signing icon
.DEFAULT_GOAL := help

help: ## List the available commands
	@awk -F':.*## ' '/^[a-z-]+:.*## /{printf "  %-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

ci: format analyze test android-test check-signing ## Run every check, as the CI does

format: ## Check the code formatting
	dart format --output=none --set-exit-if-changed lib test tool

analyze: ## Run the analyzer (no finding allowed)
	flutter analyze

test: ## Run the tests and print line coverage
	flutter test --coverage
	@awk -F'[:,]' '/^SF:/{f=$$2} /^LF:/{lf[f]=$$2; tf+=$$2} /^LH:/{lh[f]=$$2; th+=$$2} \
	  END{for (k in lf) printf "%5.1f%%  %s\n", 100*lh[k]/lf[k], k; printf "%5.1f%%  total\n", 100*th/tf}' \
	  coverage/lcov.info | sort -k2

android-test: ## Run the Android side's unit tests (the timer's music)
	tool/android_test.sh

check-signing: ## Check that an incomplete signing file fails the release build
	tool/check_signing.sh

icon: ## Draw the app icon into the Android resources and docs/images
	flutter test tool/icon_test.dart
