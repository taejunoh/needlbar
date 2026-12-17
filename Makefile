.PHONY: rust swift swift-test acceptance-test acceptance-build-test native-acceptance-harness-test provider-brand-assets-test install-ci-ripgrep-test rust-release-profile-test widget-extension-test package-test notarize-test release-tools-test release-contract release-contract-test hooks clean-dist-test install-local-test app-icon-test window-watch-test test run package smoke clean-dist verify-local settings-native-review

# The Launch Services tool that clean-dist uses to forget dist/Needlbar.app. The directory itself is
# not configurable: package-app.sh and smoke-app.sh always use <repo>/dist, and clean-dist runs rm -rf.
LSREGISTER ?= /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

rust:
	./scripts/build-rust.sh

swift: rust
	swift build

swift-test:
	@set -e; \
	symbols_file=''; \
	feature_build_started=0; \
	restore_bridge() { \
		status=$$?; \
		trap - EXIT INT TERM; \
		restore_status=0; \
		if [ $$feature_build_started -eq 1 ]; then \
			if ! ./scripts/build-rust.sh; then restore_status=1; fi; \
			if [ $$restore_status -eq 0 ]; then \
				if ! strings target/release/libneedlbar_bridge.a > "$$symbols_file"; then \
					echo "failed to inspect restored bridge archive" >&2; \
					restore_status=1; \
				else \
					if grep -F 'needlbar_test_' "$$symbols_file" >/dev/null || grep -F 'analytics_diagnostic_probe' "$$symbols_file" >/dev/null || grep -F 'diagnostic_probe' "$$symbols_file" >/dev/null; then \
						echo "restored bridge archive contains test-only symbols" >&2; \
						restore_status=1; \
					else \
						grep_status=$$?; \
						if [ $$grep_status -gt 1 ]; then \
							echo "failed to inspect restored bridge symbols" >&2; \
							restore_status=1; \
						fi; \
					fi; \
				fi; \
			fi; \
		fi; \
		if [ -n "$$symbols_file" ]; then rm -f "$$symbols_file" || restore_status=1; fi; \
		swift package clean || restore_status=1; \
		if [ $$restore_status -ne 0 ]; then exit $$restore_status; fi; \
		if [ $$status -ne 0 ]; then exit $$status; fi; \
		exit 0; \
	}; \
	trap restore_bridge EXIT; \
	trap 'exit 130' INT; \
	trap 'exit 143' TERM; \
	symbols_file=$$(mktemp "$${TMPDIR:-/tmp}/needlbar-symbols.XXXXXX"); \
	feature_build_started=1; \
	./scripts/build-rust.sh --features bridge-test-runtime; \
	strings target/release/libneedlbar_bridge.a > "$$symbols_file"; \
	grep -F 'needlbar_test_install_fixture_runtime' "$$symbols_file" >/dev/null; \
	grep -F 'needlbar_test_clear_fixture_runtime' "$$symbols_file" >/dev/null; \
	swift package clean; \
	./scripts/tests/run-swift-tests.sh swift test $(if $(SWIFT_TEST_FILTER),--filter $(SWIFT_TEST_FILTER))

acceptance-test:
	@set -e; \
	  status=0; \
	  trap 'restore=$$?; ./scripts/build-rust.sh >/dev/null 2>&1 || restore=1; exit $$restore' EXIT; \
	  ./scripts/build-rust.sh --features bridge-test-runtime; \
	  swift package clean; \
	  swift test -Xswiftc -DNEEDLBAR_ACCEPTANCE_DRIVER $(if $(ACCEPTANCE_TEST_FILTER),--filter $(ACCEPTANCE_TEST_FILTER),--filter AcceptanceFixtureTests)

acceptance-build-test:
	./scripts/tests/acceptance-build-isolation-tests.sh

native-acceptance-harness-test:
	./scripts/tests/native-acceptance-harness-tests.sh

bridge-archive-test:
	./scripts/tests/verify-public-bridge-surface-tests.sh

provider-brand-assets-test:
	./scripts/tests/provider-brand-assets-tests.sh

rust-release-profile-test:
	./scripts/tests/rust-release-profile-tests.sh

install-ci-ripgrep-test:
	./scripts/tests/install-ci-ripgrep-tests.sh

widget-extension-test:
	./scripts/tests/widget-extension-search-guard-tests.sh
	./scripts/tests/widget-extension-tests.sh

package-test:
	./scripts/tests/package-app-tests.sh

notarize-test:
	./scripts/tests/notarize-app-tests.sh

release-tools-test:
	./scripts/tests/release-tools-tests.sh

# The release contract: the public record, README, STATUS, notes, plists and release.yml agree.
release-contract:
	ruby scripts/release/release-contract.rb

release-contract-test:
	./scripts/tests/release-contract-tests.sh

# Opt in to the pre-push hook that runs the release contract on pushes that touch what it reads.
# The setting is shared by every worktree of the clone; turn it off with `git config --unset core.hooksPath`.
hooks:
	@current=$$(git config --get core.hooksPath || true); \
	if [ -n "$$current" ] && [ "$$current" != .githooks ]; then \
		echo "core.hooksPath is already $$current; not changing it" >&2; exit 1; \
	fi; \
	git config core.hooksPath .githooks && echo "pre-push hook enabled (git push --no-verify skips it)"

clean-dist-test:
	./scripts/tests/clean-dist-tests.sh

install-local-test:
	./scripts/tests/install-local-tests.sh

app-icon-test:
	./scripts/tests/app-icon-tests.sh

window-watch-test:
	./scripts/tests/window-watch-tests.sh

test:
	$(MAKE) rust-release-profile-test
	cargo test --workspace --features bridge-test-runtime
	sh ./scripts/tests/vendor-tokscale-test.sh
	$(MAKE) bridge-archive-test
	$(MAKE) window-watch-test
	$(MAKE) swift-test
	$(MAKE) provider-brand-assets-test
	$(MAKE) install-ci-ripgrep-test
	$(MAKE) widget-extension-test
	$(MAKE) package-test
	$(MAKE) notarize-test
	$(MAKE) release-contract-test
	$(MAKE) release-tools-test
	$(MAKE) clean-dist-test
	$(MAKE) install-local-test
	$(MAKE) app-icon-test

run: rust
	swift run Needlbar

settings-native-review: rust
	swift run NeedlbarSettingsStudioReview --settings-studio-review

.PHONY: claude-api-balance-feasibility claude-api-balance-feasibility-clear claude-api-balance-feasibility-clear-test

claude-api-balance-feasibility:
	swift run NeedlbarClaudeAPIBalanceFeasibility --claude-api-balance-feasibility

claude-api-balance-feasibility-clear:
	swift run NeedlbarClaudeAPIBalanceFeasibility --clear-claude-api-balance-feasibility-store

claude-api-balance-feasibility-clear-test:
	sh ./scripts/tests/claude-api-balance-feasibility-clear-tests.sh

package:
	./scripts/package-app.sh

smoke:
	./scripts/smoke-app.sh

# A package or smoke build shares its bundle and widget IDs with the installed app, so a copy left
# in dist/ can take over the widget registration. Unregister it, then delete dist/. Safe without dist/.
clean-dist:
	@set -e; \
	dist='$(abspath $(dir $(firstword $(MAKEFILE_LIST))))/dist'; \
	if [ -d "$$dist/Needlbar.app" ]; then \
		if [ -x "$(LSREGISTER)" ]; then \
			"$(LSREGISTER)" -u "$$dist/Needlbar.app" || echo "clean-dist: lsregister -u failed for $$dist/Needlbar.app" >&2; \
		fi; \
	fi; \
	rm -rf "$$dist"

# package then smoke, then clean-dist always. Fails when package or smoke (or the cleanup) fails;
# the exit status is non-zero, not necessarily the failing step's own code.
# NEEDLBAR_TEAM_ID and the other package settings pass through the environment unchanged.
verify-local:
	@status=0; \
	trap '$(MAKE) --no-print-directory clean-dist; exit 130' INT; \
	trap '$(MAKE) --no-print-directory clean-dist; exit 143' TERM; \
	{ $(MAKE) package && $(MAKE) smoke; } || status=$$?; \
	trap - INT TERM; \
	$(MAKE) --no-print-directory clean-dist || { [ $$status -ne 0 ] || status=$$?; }; \
	exit $$status
