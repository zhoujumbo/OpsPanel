GOCMD=go
GOBUILD=$(GOCMD) build
GOCLEAN=$(GOCMD) clean
GOARCH=$(shell go env GOARCH)
GOOS=$(shell go env GOOS )

BASE_PATH := $(shell pwd)
BUILD_PATH = $(BASE_PATH)/build
WEB_PATH=$(BASE_PATH)/frontend
ASSERT_PATH= $(BASE_PATH)/core/cmd/server/web/assets

CORE_PATH=$(BASE_PATH)/core
CORE_MAIN=$(CORE_PATH)/cmd/server/main.go
CORE_NAME=1panel-core

AGENT_PATH=$(BASE_PATH)/agent
AGENT_MAIN=$(AGENT_PATH)/cmd/server/main.go
AGENT_NAME=1panel-agent

DEPLOY_ARCH ?= amd64
DEPLOY_VERSION ?= $(shell cat $(BASE_PATH)/deploy/VERSION 2>/dev/null)

clean_assets:
	rm -rf $(ASSERT_PATH)

upx_bin:
	upx $(BUILD_PATH)/$(CORE_NAME)
	upx $(BUILD_PATH)/$(AGENT_NAME)

build_frontend:
	cd $(WEB_PATH) && npm install && npm run build:pro

build_core_on_linux:
	cd $(CORE_PATH) \
	&& CGO_ENABLED=0 GOOS=$(GOOS) GOARCH=$(GOARCH) $(GOBUILD) -trimpath -ldflags '-s -w' -o $(BUILD_PATH)/$(CORE_NAME) $(CORE_MAIN)

prepare_vm_helper:
	bash $(AGENT_PATH)/utils/vm/helper/prepare.sh

build_agent_on_linux: prepare_vm_helper
	cd $(AGENT_PATH) \
    && CGO_ENABLED=0 GOOS=$(GOOS) GOARCH=$(GOARCH) $(GOBUILD) -trimpath -ldflags '-s -w' -o $(BUILD_PATH)/$(AGENT_NAME) $(AGENT_MAIN)

build_core_on_darwin:
	cd $(CORE_PATH) \
	&&  CGO_ENABLED=0 GOOS=linux GOARCH=amd64 $(GOBUILD) -trimpath -ldflags '-s -w'  -o $(BUILD_PATH)/$(CORE_NAME) $(CORE_MAIN)

build_agent_on_darwin: prepare_vm_helper
	cd $(AGENT_PATH) \
    &&  CGO_ENABLED=0 GOOS=linux GOARCH=amd64 $(GOBUILD) -trimpath -ldflags '-s -w'  -o $(BUILD_PATH)/$(AGENT_NAME) $(AGENT_MAIN)

build_all: build_frontend build_core_on_linux build_agent_on_linux

build_on_local: clean_assets build_frontend build_core_on_darwin build_agent_on_darwin

# 本地源码打包为离线安装包：build/deploy/1panel-<version>-linux-<arch>.tar.gz
deploy_package:
	PANEL_VERSION=$(DEPLOY_VERSION) PANEL_ARCH=$(DEPLOY_ARCH) bash $(BASE_PATH)/deploy/build.sh

# 复用已构建的前端静态资源（core/cmd/server/web），只重编后端并打包
deploy_package_no_frontend:
	PANEL_VERSION=$(DEPLOY_VERSION) PANEL_ARCH=$(DEPLOY_ARCH) SKIP_FRONTEND=1 bash $(BASE_PATH)/deploy/build.sh

# 同时生成可供 deploy/quick_start.sh 使用的在线安装目录 build/deploy/repo
deploy_repo:
	PANEL_VERSION=$(DEPLOY_VERSION) PANEL_ARCH=$(DEPLOY_ARCH) PUBLISH_REPO=true bash $(BASE_PATH)/deploy/build.sh

deploy_clean:
	rm -rf $(BUILD_PATH)/deploy
