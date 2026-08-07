.PHONY: help dev stop build pkg clean

help: ## List available targets
	@grep -hE '^[a-z-]+:.*##' $(MAKEFILE_LIST) | sed 's/:.*##/\t/' | expand -t16

dev: ## Build (if needed) and launch all three daemons, open the browser
	bash scripts/dev-launch.command

stop: ## Stop the three daemons started by `make dev`
	bash scripts/dev-stop.command

build: ## Build the three binaries into ./bin without launching anything
	bash scripts/build-all.sh --force

pkg: ## Build a distributable .pkg — usage: make pkg VERSION=0.1.0
	bash pkg/build-pkg.sh $(VERSION)

clean: ## Remove build output and local dev data (keeps generated tokens)
	rm -rf bin web-dist data/logs data/kern-orch data/kern-ui data/kern-memory
