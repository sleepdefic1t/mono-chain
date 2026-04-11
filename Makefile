#!/usr/bin/make -f

APPNAME := mono

PACKAGES_NOSIMULATION = $(shell go list ./... | grep -v '/simulation')

# Ensure all tags are fetched
VERSION_RAW := $(shell git describe --tags --always --match "v*" 2>/dev/null)
VERSION := $(shell echo $(VERSION_RAW) | sed -E 's/^v?([0-9]+\.[0-9]+\.[0-9]+.*)/\1/')

# Fallback if the version is just a commit hash (not semver-like)
ifeq ($(findstring .,$(VERSION)),)
	VERSION := 0.0.0-$(VERSION_RAW)
endif
export VERSION
export LTMVERSION := $(shell go list -m github.com/cometbft/cometbft | sed 's:.* ::')
export COMMIT := $(shell git log -1 --format='%H')
LEDGER_ENABLED ?= true
BUILDDIR ?= $(CURDIR)/build
SIMAPP = ./app
HTTPS_GIT := https://github.com/monolythium/mono-chain.git

# process build tags
build_tags = netgo
ifeq ($(LEDGER_ENABLED),true)
	UNAME_S = $(shell uname -s)
	ifeq ($(UNAME_S),OpenBSD)
		$(warning OpenBSD detected, disabling ledger support (https://github.com/cosmos/cosmos-sdk/issues/1988))
	else
		GCC = $(shell command -v gcc 2> /dev/null)
		ifeq ($(GCC),)
			$(error gcc not installed for ledger support, please install or set LEDGER_ENABLED=false)
		else
			build_tags += ledger
		endif
	endif
endif

ifeq (secp,$(findstring secp,$(COSMOS_BUILD_OPTIONS)))
	build_tags += libsecp256k1_sdk
endif

whitespace :=
whitespace += $(whitespace)
comma := ,
build_tags_comma_sep := $(subst $(whitespace),$(comma),$(build_tags))

# process linker flags
ldflags = -X github.com/cosmos/cosmos-sdk/version.Name=$(APPNAME) \
	-X github.com/cosmos/cosmos-sdk/version.AppName=$(APPNAME)d \
	-X github.com/cosmos/cosmos-sdk/version.Version=$(VERSION) \
	-X github.com/cosmos/cosmos-sdk/version.Commit=$(COMMIT) \
	-X "github.com/cometbft/cometbft/version.TMCoreSemVer=$(LTMVERSION)" \
	-X "github.com/cosmos/cosmos-sdk/version.BuildTags=$(build_tags_comma_sep)"

# DB backend selection
ifeq (cleveldb,$(findstring cleveldb,$(COSMOS_BUILD_OPTIONS)))
	build_tags += gcc
endif
ifeq (badgerdb,$(findstring badgerdb,$(COSMOS_BUILD_OPTIONS)))
	build_tags += badgerdb
endif
# handle rocksdb
ifeq (rocksdb,$(findstring rocksdb,$(COSMOS_BUILD_OPTIONS)))
	CGO_ENABLED=1
	build_tags += rocksdb
endif
# handle boltdb
ifeq (boltdb,$(findstring boltdb,$(COSMOS_BUILD_OPTIONS)))
	build_tags += boltdb
endif

ifeq (,$(findstring nostrip,$(COSMOS_BUILD_OPTIONS)))
	ldflags += -w -s
endif
ldflags += $(GO_LDFLAGS)
ldflags := $(strip $(ldflags))

build_tags += $(BUILD_TAGS)
build_tags := $(strip $(build_tags))

BUILD_FLAGS := -tags "$(build_tags)" -ldflags '$(ldflags)'
# check for nostrip option
ifeq (,$(findstring nostrip,$(COSMOS_BUILD_OPTIONS)))
	BUILD_FLAGS += -trimpath
endif

# Check for debug option
ifeq (debug,$(findstring debug,$(COSMOS_BUILD_OPTIONS)))
	BUILD_FLAGS += -gcflags "all=-N -l"
endif

all: build lint test vulncheck

###############################################################################
###                                  Build                                  ###
###############################################################################

BUILD_TARGETS := build install

build: BUILD_ARGS=-o $(BUILDDIR)/

$(BUILD_TARGETS): go.sum $(BUILDDIR)/
	@go $@ -mod=readonly $(BUILD_FLAGS) $(BUILD_ARGS) ./...

$(BUILDDIR)/:
	@mkdir -p $(BUILDDIR)/

.PHONY: build install

vulncheck: $(BUILDDIR)/
	@GOBIN=$(BUILDDIR) go install golang.org/x/vuln/cmd/govulncheck@latest
	@$(BUILDDIR)/govulncheck ./...

distclean: clean
clean:
	@rm -rf $(BUILDDIR)/

.PHONY: distclean clean

###############################################################################
###                          Tools & Dependencies                           ###
###############################################################################

go.sum: go.mod
	@echo "Ensure dependencies have not been modified ..." >&2
	@go mod verify
	@go mod tidy

tidy-all:
	@go mod tidy

.PHONY: tidy-all

###############################################################################
###                              Documentation                              ###
###############################################################################

godocs:
	@echo "--> Wait a few seconds and visit http://localhost:6060/pkg/github.com/monolythium/mono-chain/types"
	@go install golang.org/x/tools/cmd/godoc@latest
	@godoc -http=:6060

.PHONY: godocs

###############################################################################
###                                 Tests                                   ###
###############################################################################

CURRENT_DIR = $(shell pwd)

test: test-unit
test-all: test-unit test-race

test-unit:
	@echo "Running unit tests..."
	@go test -mod=readonly -v -timeout 30m ./...

test-race:
	@echo "Running unit tests with race detection..."
	@go test -mod=readonly -v -race -count=1 -timeout 30m $(PACKAGES_NOSIMULATION)

.PHONY: test test-unit test-race test-all

###############################################################################
###                               Simulation                                ###
###############################################################################

test-sim-nondeterminism:
	@echo "Running non-determinism test..."
	@cd $(CURRENT_DIR)/$(SIMAPP) && go test -failfast -mod=readonly -timeout=30m -tags='sims' -run TestAppStateDeterminism \
			-NumBlocks=100 -BlockSize=200 -Period=0

test-sim-multi-seed-short:
	@echo "Running short multi-seed application simulation. This may take awhile!"
	@cd $(CURRENT_DIR)/$(SIMAPP) && go test -failfast -mod=readonly -timeout 30m -tags='sims' -run TestFullAppSimulation \
			-NumBlocks=50 -Period=10

test-sim-multi-seed-long:
	@echo "Running long multi-seed application simulation. This may take awhile!"
	@cd $(CURRENT_DIR)/$(SIMAPP) && go test -failfast -mod=readonly -timeout=1h -tags='sims' -run TestFullAppSimulation \
			-NumBlocks=500 -Period=50

.PHONY: test-sim-nondeterminism test-sim-multi-seed-short test-sim-multi-seed-long

###############################################################################
###                                Benchmark                                ###
###############################################################################

benchmark:
	@go test -mod=readonly -run=^$ -bench=. $(PACKAGES_NOSIMULATION)

.PHONY: benchmark

###############################################################################
###                                Linting                                  ###
###############################################################################

golangci_version = v2.11.4

lint-install:
	@echo "--> Installing golangci-lint $(golangci_version)"
	@go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@$(golangci_version)

lint:
	@echo "--> Running linter on all files"
	@$(MAKE) lint-install
	@golangci-lint run --timeout=15m

lint-fix:
	@echo "--> Running linter"
	@$(MAKE) lint-install
	@golangci-lint run --fix --timeout=15m

.PHONY: lint lint-fix

###############################################################################
###                                Protobuf                                 ###
###############################################################################

proto-all: proto-format proto-lint proto-gen

proto-gen:
	@echo "proto-gen"
	@echo "Generating protobuf files"
	@sh ./scripts/protocgen.sh

proto-format:
	@echo "proto-format"
	@echo "Formatting protobuf files"
	@find ./proto -name "*.proto" -exec clang-format -i {} \;

proto-lint:
	@echo "proto-lint"
	@echo "Linting protobuf files"
	@buf lint --error-format=json

proto-check-breaking:
	@echo "proto-breaking"
	@echo "Checking for breaking changes"
	@buf breaking --against $(HTTPS_GIT)#branch=main

.PHONY: proto-all proto-gen proto-format proto-lint proto-check-breaking
