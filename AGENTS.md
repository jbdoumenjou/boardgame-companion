# Rules for coding agents

These rules apply to people as well as coding agents.

## Simplicity

Keep it simple (KISS) and build only what is needed now (YAGNI). Keep code,
docs, comments and reviews concise. Keep changes focused. Prefer the Flutter SDK
and Dart standard library; a new package needs a reason a reviewer would accept.

## Language

Code, identifiers, comments, commit messages and docs are in English. One
exception: `web/guide/`, the install guide for the family, is in French, with
its English twin in `web/guide/en/`. Change both together.

## Code

- One folder per tool under `lib/features/`, added to the home screen in
  `lib/features/home/home_page.dart`.
- Keep game rules in plain Dart classes, separate from widgets, so they are easy
  to test.
- Randomness that players rely on uses `Random.secure()`; tests inject a seeded
  `Random`.

## Tests

- Every behavior change comes with tests. A bug fix comes with a test that fails
  before the fix.
- Rules: unit tests. Screens: widget tests that drive the UI with simulated taps
  and fingers (`tester.startGesture`), like Playwright does for a web app.
- Tests that need a real device (`integration_test`) only when a widget test
  cannot cover the behavior.
- Keep coverage close to 100%: an uncovered line is either tested or removed.

## Docs

A change that users or contributors can notice updates the docs that describe
it, in the same pull request: the README, `docs/` and the install guide. If a
README GIF no longer matches the app, record it again or say so in the pull
request.

## Before you push

- `make ci` passes: formatting, analyzer with no finding, tests.
- Commits are signed off (`git commit -s`).

## Reviews

Follow the [review guide](docs/review.md). Never merge as part of a review.
After opening a pull request, answer its reviews until no change is
requested, as the guide describes.
