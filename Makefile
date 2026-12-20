# Same checks as the CI. Run `make ci` before pushing.

.PHONY: ci format analyze test

ci: format analyze test

format:
	dart format --output=none --set-exit-if-changed lib test

analyze:
	flutter analyze

# Prints line coverage per file and in total.
test:
	flutter test --coverage
	@awk -F'[:,]' '/^SF:/{f=$$2} /^LF:/{lf[f]=$$2; tf+=$$2} /^LH:/{lh[f]=$$2; th+=$$2} \
	  END{for (k in lf) printf "%5.1f%%  %s\n", 100*lh[k]/lf[k], k; printf "%5.1f%%  total\n", 100*th/tf}' \
	  coverage/lcov.info | sort -k2
