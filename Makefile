# Same checks as the CI. Run `make ci` before pushing.
# Document a target with `## <description>` on its line to list it in `make help`.

.PHONY: help ci format analyze test web-test android-test check-signing web icon cats-gif timer-gif scores-gif
.DEFAULT_GOAL := help

help: ## List the available commands
	@awk -F':.*## ' '/^[a-z-]+:.*## /{printf "  %-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

ci: format analyze test web-test android-test check-signing ## Run every check, as the CI does

format: ## Check the code formatting
	dart format --output=none --set-exit-if-changed lib test tool

analyze: ## Run the analyzer (no finding allowed)
	flutter analyze

test: ## Run the tests and print line coverage
	flutter test --coverage
	@awk -F'[:,]' '/^SF:/{f=$$2} /^LF:/{lf[f]=$$2; tf+=$$2} /^LH:/{lh[f]=$$2; th+=$$2} \
	  END{for (k in lf) printf "%5.1f%%  %s\n", 100*lh[k]/lf[k], k; printf "%5.1f%%  total\n", 100*th/tf}' \
	  coverage/lcov.info | sort -k2

web-test: ## Run the tests in Chrome, as the web version runs
	CHROME_EXECUTABLE="$${CHROME_EXECUTABLE:-$$(command -v google-chrome google-chrome-stable chromium | head -1)}" \
	  flutter test --platform chrome

android-test: ## Run the Android side's unit tests (the timer's music)
	tool/android_test.sh

check-signing: ## Check that an incomplete signing file fails the release build
	tool/check_signing.sh

web: ## Build the web app for GitHub Pages into build/web
	flutter build web --release --base-href /boardgame-companion/ --no-web-resources-cdn

icon: ## Draw the app icon into the Android and web resources and docs/images
	flutter test tool/icon_test.dart

cats-gif: ## Record the cat battle's README GIF (needs ImageMagick)
	$(call gif,cats)

timer-gif: ## Record the sand timer's README GIF (needs ImageMagick)
	$(call gif,timer)

scores-gif: ## Record the score keeper's README GIF (needs ImageMagick)
	$(call gif,scores)

# Runs tool/$(1)_gif_test.dart, then joins its frames into docs/images/$(1).gif.
# One palette for every frame, so unchanged pixels stay the same from frame to
# frame: the optimizer can then skip them without leaving stale ones behind.
define gif
	flutter test tool/$(1)_gif_test.dart
	cd build/$(1)_gif && magick $$(awk '{print $$2}' manifest.txt) -resize 300x -append \
	  +dither -colors 128 -unique-colors palette.png
	cd build/$(1)_gif && magick $$(awk '{printf "-delay %s %s ", $$1, $$2}' manifest.txt) \
	  -resize 300x +dither -remap palette.png -layers Optimize -loop 0 ../../docs/images/$(1).gif
endef
