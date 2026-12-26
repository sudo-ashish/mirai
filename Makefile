CC ?= gcc
CFLAGS ?= -O2 -Wall -Wextra
BIN_DIR = bin
SRC_DIR = src
PREFIX ?= $(HOME)/.local
DATA_DIR ?= $(PREFIX)/share/mirai
APPS_DIR ?= $(PREFIX)/share/applications

TARGET = $(BIN_DIR)/mirai-lockstate-monitor
BT_AGENT_TARGET = $(BIN_DIR)/mirai-bluetooth-agent

.PHONY: all clean install deploy

all: $(TARGET) $(BT_AGENT_TARGET)

$(TARGET): $(SRC_DIR)/mirai-lockstate-monitor.c
	@mkdir -p $(BIN_DIR)
	$(CC) $(CFLAGS) $< -o $@

$(BT_AGENT_TARGET): $(SRC_DIR)/mirai-bluetooth-agent.c
	@mkdir -p $(BIN_DIR)
	$(CC) $(CFLAGS) $< -lsystemd -o $@

clean:
	rm -f $(TARGET) $(BT_AGENT_TARGET)

CONFIG_HOME ?= $(HOME)/.config

install: all
	@mkdir -p $(PREFIX)/bin
	@mkdir -p $(DATA_DIR)/quickshell
	@mkdir -p $(DATA_DIR)/hypr
	@mkdir -p $(DATA_DIR)/zsh
	@mkdir -p $(APPS_DIR)
	@mkdir -p $(CONFIG_HOME)/kitty $(CONFIG_HOME)/nvim $(CONFIG_HOME)/themes $(CONFIG_HOME)/zsh $(CONFIG_HOME)/VSCodium/User
	install -m 755 bin/default-browser $(PREFIX)/bin/default-browser
	install -m 755 bin/mirai $(PREFIX)/bin/mirai
	install -m 755 bin/mirai-theme-apply $(PREFIX)/bin/mirai-theme-apply
	install -m 755 bin/mirai-lockstate-monitor $(PREFIX)/bin/mirai-lockstate-monitor
	install -m 755 bin/mirai-bluetooth $(PREFIX)/bin/mirai-bluetooth
	install -m 755 bin/mirai-bluetooth-agent $(PREFIX)/bin/mirai-bluetooth-agent
	install -m 755 bin/mirai-clipboard-monitor $(PREFIX)/bin/mirai-clipboard-monitor
	install -m 755 bin/mirai-pkg $(PREFIX)/bin/mirai-pkg
	install -m 755 bin/mirai-dns $(PREFIX)/bin/mirai-dns
	install -m 755 bin/mirai-screenshot $(PREFIX)/bin/mirai-screenshot
	install -m 755 bin/mirai-wallpaper $(PREFIX)/bin/mirai-wallpaper
	install -m 755 bin/mirai-icon-cache $(PREFIX)/bin/mirai-icon-cache
	install -m 755 bin/mirai-network-qr $(PREFIX)/bin/mirai-network-qr
	install -m 755 bin/mirai-shelf $(PREFIX)/bin/mirai-shelf
	install -m 755 bin/mirai-qshelf $(PREFIX)/bin/mirai-qshelf
	install -m 755 bin/tui-launch $(PREFIX)/bin/tui-launch
	install -m 755 bin/webapp-create $(PREFIX)/bin/webapp-create
	rm -rf $(DATA_DIR)/quickshell/*
	cp -r quickshell/* $(DATA_DIR)/quickshell/
	rm -rf $(DATA_DIR)/hypr
	mkdir -p $(DATA_DIR)/hypr
	cp -rf hypr/. $(DATA_DIR)/hypr/
	rm -rf $(DATA_DIR)/zsh
	mkdir -p $(DATA_DIR)/zsh
	cp -rf zsh/. $(DATA_DIR)/zsh/
	cp -rf zsh/. $(CONFIG_HOME)/zsh/
	cp -rf kitty/. $(CONFIG_HOME)/kitty/
	cp -rf nvim/. $(CONFIG_HOME)/nvim/
	cp -rf themes/. $(CONFIG_HOME)/themes/
	install -m 644 assets/vscodium/settings.json $(CONFIG_HOME)/VSCodium/User/settings.json
	@if command -v antigravity-ide >/dev/null 2>&1 || [ -d "$(CONFIG_HOME)/Antigravity IDE" ]; then \
		mkdir -p "$(CONFIG_HOME)/Antigravity IDE/User" && \
		install -m 644 assets/antigravity/settings.json "$(CONFIG_HOME)/Antigravity IDE/User/settings.json"; \
	fi
	@printf '[Desktop Entry]\nType=Application\nName=Mirai Settings\nGenericName=Desktop Settings\nComment=Configure Mirai appearance, network, bluetooth, audio, displays, and system\nExec=mirai settings open\nIcon=preferences-system\nTerminal=false\nCategories=Settings;DesktopSettings;System;\nKeywords=settings;preferences;theme;wallpaper;wifi;bluetooth;audio;display;bar;pill;\nStartupNotify=false\n' > $(APPS_DIR)/mirai-settings.desktop
	@printf '[Desktop Entry]\nType=Application\nName=Mirai App Installer\nGenericName=Package Manager\nComment=Search, inspect, install, and remove Arch Linux & AUR packages\nExec=mirai pkg open\nIcon=system-software-install\nTerminal=false\nCategories=System;PackageManager;\nKeywords=packages;install;uninstall;app;store;arch;aur;pacman;yay;\nStartupNotify=false\n' > $(APPS_DIR)/mirai-pkg.desktop
	@echo "Mirai successfully installed and deployed to $(DATA_DIR)."
