CC ?= gcc
CFLAGS ?= -O2 -Wall -Wextra
BUILD_DIR ?= build
PREFIX ?= $(HOME)/.local
DATA_DIR ?= $(or $(XDG_DATA_HOME),$(PREFIX)/share)/mirai
CONFIG_HOME ?= $(or $(XDG_CONFIG_HOME),$(HOME)/.config)
APPS_DIR ?= $(or $(XDG_DATA_HOME),$(PREFIX)/share)/applications
DEPLOY = MIRAI_DEPLOY_DIR="$(DESTDIR)$(DATA_DIR)" XDG_BIN_HOME="$(DESTDIR)$(or $(XDG_BIN_HOME),$(PREFIX)/bin)" XDG_STATE_HOME="$(DESTDIR)$(or $(XDG_STATE_HOME),$(HOME)/.local/state)" python3 lib/deploy.py

.PHONY: all build clean install deploy check test lint
all: $(BUILD_DIR)/mirai-lockstate-monitor $(BUILD_DIR)/mirai-bluetooth-agent
build: all

$(BUILD_DIR)/mirai-%: src/mirai-%.c
	@mkdir -p "$(@D)"
	$(CC) $(CFLAGS) "$<" -o "$@" $(if $(filter bluetooth-agent,$*),-lsystemd)

clean:
	rm -f "$(BUILD_DIR)/mirai-lockstate-monitor" "$(BUILD_DIR)/mirai-bluetooth-agent"

deploy:
	$(DEPLOY) all

install: deploy
	install -d "$(DESTDIR)$(APPS_DIR)" "$(DESTDIR)$(CONFIG_HOME)/VSCodium/User"
	install -m644 assets/applications/*.desktop "$(DESTDIR)$(APPS_DIR)/"
	for d in kitty nvim zsh; do cp -rn "$$d" "$(DESTDIR)$(CONFIG_HOME)/" || exit 1; done
	if [ ! -e "$(DESTDIR)$(CONFIG_HOME)/themes" ]; then cp -r themes "$(DESTDIR)$(CONFIG_HOME)/"; fi
	cp -n assets/vscodium/settings.json "$(DESTDIR)$(CONFIG_HOME)/VSCodium/User/"
	@if [ -d "$(DESTDIR)$(CONFIG_HOME)/Antigravity IDE" ] || command -v antigravity-ide >/dev/null; then \
		mkdir -p "$(DESTDIR)$(CONFIG_HOME)/Antigravity IDE/User" && \
		cp -n assets/antigravity/settings.json "$(DESTDIR)$(CONFIG_HOME)/Antigravity IDE/User/"; fi

lint:
	bash tests/lint.sh
test:
	python3 tests/deploy.py
	python3 tests/updates.py
	python3 tests/display.py
	bash tests/network.sh
	node tests/packages.js
check: all lint test

.PHONY: test-session
test-session:
	bash tests/session.sh
	bash tests/settings.sh

.PHONY: test-icons
test-icons:
	python3 tests/icons.py
