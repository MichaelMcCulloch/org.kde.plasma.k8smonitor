PLUGIN_ID := org.kde.plasma.k8smonitor
INSTALL_DIR := $(HOME)/.local/share/plasma/plasmoids/$(PLUGIN_ID)

.PHONY: install uninstall test

install:
	mkdir -p $(INSTALL_DIR)
	cp -r ./k8s-monitor/contents $(INSTALL_DIR)/
	cp ./k8s-monitor/metadata.json $(INSTALL_DIR)/
	@echo "Installed to $(INSTALL_DIR)"
	@echo "Restart plasmashell or log out/in to pick up changes:"
	@echo "  kquitapp6 plasmashell && kstart plasmashell"

uninstall:
	rm -rf $(INSTALL_DIR)
	@echo "Uninstalled $(PLUGIN_ID)"

test:
	plasmoidviewer -a $(PLUGIN_ID) 2>&1 || plasmoidviewer -a ./k8s-monitor 2>&1