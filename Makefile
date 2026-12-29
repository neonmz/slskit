BUILD    := build
SWIFTC   ?= swiftc
SWIFTFLAGS := -O -swift-version 5

BINDIR   := /usr/local/bin
LIBEXECDIR := /usr/local/libexec/slskit
LAUNCHDAEMONS := /Library/LaunchDaemons

INSTALL_USER := $(if $(SUDO_USER),$(SUDO_USER),$(shell id -un))
INSTALL_UID  := $(shell id -u $(INSTALL_USER))
INSTALL_HOME := $(shell dscl . -read /Users/$(INSTALL_USER) NFSHomeDirectory 2>/dev/null | awk '{print $$2}')
SERVICE  := io.github.neonmz.slskit.gate.$(INSTALL_UID)
PLIST    := $(BUILD)/$(SERVICE).plist

.PHONY: all build check install clean

all: build

build: $(BUILD)/slsctl $(BUILD)/sls_gate $(BUILD)/sls_daemon $(PLIST)

$(BUILD)/slsctl: src/slsctl.swift
	@mkdir -p $(BUILD)
	$(SWIFTC) $(SWIFTFLAGS) -o $@ $<

$(BUILD)/sls_gate: src/sls_gate.swift
	@mkdir -p $(BUILD)
	$(SWIFTC) $(SWIFTFLAGS) -o $@ $<

$(BUILD)/sls_daemon: src/sls_daemon.swift
	@mkdir -p $(BUILD)
	$(SWIFTC) $(SWIFTFLAGS) -o $@ $<

$(PLIST): src/io.github.neonmz.slskit.gate.plist.in
	@mkdir -p $(BUILD)
	sed -e 's|@SERVICE@|$(SERVICE)|g' \
	    -e 's|@HELPER@|$(LIBEXECDIR)/sls_gate|g' \
	    -e 's|@LOG@|$(INSTALL_HOME)/.local/sls/gate.log|g' \
	    -e 's|@USER@|$(INSTALL_USER)|g' $< > $@

check: build
	swiftc -typecheck -swift-version 5 src/slsctl.swift
	swiftc -typecheck -swift-version 5 src/sls_gate.swift
	swiftc -typecheck -swift-version 5 src/sls_daemon.swift
	plutil -lint $(PLIST)
	$(BUILD)/sls_gate --selftest src/sls_commands.json

install: build
	sudo install -d $(BINDIR) $(LIBEXECDIR) $(LAUNCHDAEMONS)
	sudo install -m 755 $(BUILD)/slsctl $(BINDIR)/slsctl
	sudo install -m 755 $(BUILD)/sls_daemon $(BINDIR)/sls_daemon
	sudo install -m 755 $(BUILD)/sls_gate $(LIBEXECDIR)/sls_gate
	sudo install -m 600 src/sls_commands.json $(LIBEXECDIR)/commands.json
	sudo install -m 644 $(PLIST) $(LAUNCHDAEMONS)/$(SERVICE).plist
	@echo "installed; start with: sls_daemon stop && sls_daemon start"

clean:
	rm -rf $(BUILD)
