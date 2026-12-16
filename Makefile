INSTALL_DIR ?= /Applications

.PHONY: help build test app install uninstall clean

help: ## Show this help
	@grep -E '^[a-z]+:.*##' $(MAKEFILE_LIST) | awk -F ':.*## ' '{ printf "  %-10s %s\n", $$1, $$2 }'

build: ## Compile a debug build
	swift build

test: ## Run the unit tests
	swift test

app: ## Build build/WindRunner.app
	./scripts/package-app.sh

install: app ## Build and copy the app to INSTALL_DIR (default /Applications)
	rm -rf "$(INSTALL_DIR)/WindRunner.app"
	cp -R build/WindRunner.app "$(INSTALL_DIR)/"

uninstall: ## Remove the app from INSTALL_DIR
	rm -rf "$(INSTALL_DIR)/WindRunner.app"

clean: ## Remove build products
	rm -rf .build build dist
