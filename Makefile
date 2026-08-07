.PHONY: help dev stop build pkg pkg-linux clean

help: ## List available targets
	@grep -hE '^[a-z-]+:.*##' $(MAKEFILE_LIST) | sed 's/:.*##/\t/' | expand -t16

dev: ## Build (if needed) and launch all three daemons, open the browser
	bash scripts/dev-launch.command

stop: ## Stop the three daemons started by `make dev`
	bash scripts/dev-stop.command

build: ## Build the three binaries into ./bin without launching anything
	bash scripts/build-all.sh --force

pkg: ## Build a distributable macOS .pkg — usage: make pkg VERSION=0.0.1
	bash pkg/build-pkg.sh $(VERSION)

pkg-linux: ## Build a distributable .deb — usage: make pkg-linux VERSION=0.0.1 [ARCH=amd64|arm64]
	bash pkg-linux/build-deb.sh $(VERSION) $(ARCH)

clean: ## Remove build output and local dev data (keeps generated tokens)
	rm -rf bin web-dist data/logs data/kern-orch data/kern-ui data/kern-memory
