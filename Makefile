export
-include .ENV

WORKDIR=./work-dir
ROOTFS=$(WORKDIR)/rootfs
INIT_SCRIPT=$(ROOTFS)/init
INITRD_IMG=$(PWD)/$(WORKDIR)/initrd.img
MODULES_ROOT=$(ROOTFS)/lib/modules/
MODULES=$(PWD)/$(MODULES_ROOT)/$(KERNEL_VER)/kernel/
SOURCE_MODULES=/lib/modules/$(KERNEL_VER)/kernel/
MODULES_LIST=$(shell cat assets/modules.list)

# # # # # # # # # # # # # # # # # # # # # # # #
dev:
	@vim Makefile
# # # # # # # # # # # # # # # # # # # # # # # #
all: clean $(INITRD_IMG)
	@echo '<-- ($@)'

$(INITRD_IMG): initrd-content
	@#cd $(ROOTFS) && find . | cpio -o -V -H newc --owner=0:0 | pigz -9 > $(INITRD_IMG)
	@#cd $(ROOTFS) && find . | cpio -o -V -H newc --owner=0:0 | xz -T0 -6 --check=crc32 > $(INITRD_IMG)
	@cd $(ROOTFS) && find . | cpio -o -V -H newc --owner=0:0 | zstd -T0 -19 > $(INITRD_IMG)
	@echo '<-- ($@)'

initrd-content: lib-link init-scripts reinstall-busybox reinstall-modules
	@cp -frv assets/rootfs-overlay/. $(ROOTFS)/
	@echo '<-- ($@)'

lib-link: $(ROOTFS)
	@mkdir -pv $(ROOTFS)/usr/lib
	@cd $(ROOTFS) && ln -srfv ./usr/lib 
	@echo '<-- ($@)'

reinstall-busybox: $(ROOTFS) $(BUSYBOX)
	@mkdir -pv $(ROOTFS)/bin
	@rm -vf $(ROOTFS)/bin/*
	@cp -v $(BUSYBOX) $(ROOTFS)/bin/busybox.main
	@echo '--> ($@) install..'
	@cd $(ROOTFS)/bin/ && for app in $$(./busybox.main --list); do ln -sf busybox.main $$app; done
	@echo '<-- ($@)'

reinstall-modules: $(ROOTFS) reinstall-busybox
	@rm -vrf $(MODULES_ROOT)
	@mkdir -pv $(MODULES)
	@echo '--> ($@) install..'
	@cd $(SOURCE_MODULES) && cp -v --parents -t $(MODULES) $(MODULES_LIST)
	@#find "$(ROOTFS)/lib/modules" -type f -name '*.ko.xz'  -exec xz -d {} +
	@#find "$(ROOTFS)/lib/modules" -type f -name '*.ko.zst' -exec zstd -d --rm {} +
	@#find "$(ROOTFS)/lib/modules" -type f -name '*.ko.gz'  -exec gzip -d {} +
	@cd $(ROOTFS)/ && ./bin/depmod -b . $(KERNEL_VER)
	@echo '<-- ($@)'

init-scripts: $(ROOTFS)
	@cp -v assets/init $(ROOTFS)
	@chmod +x $(ROOTFS)/init
	@mkdir -pv $(ROOTFS)/init-scripts
	@cp -v assets/init-scripts/* $(ROOTFS)/init-scripts/
	@chmod +x $(ROOTFS)/init-scripts/*
	@echo '<-- ($@)'

$(ROOTFS):
	@mkdir -pv $(ROOTFS)
	@echo '<-- ($@)'

# # # # # # # # # # # # # # # # # # # # # # # #
clean:
	@rm -fvr $(WORKDIR)
	@echo '<-- ($@)'

# # # # # # # # # # # # # # # # # # # # # # # #
kvm kvm.shell kvm.ttyS0 kvm.nvme kvm.ahci kvm.normal kvm.alt_live kvm.label kvm.normal.label kvm.normal.uuid microvm:
	@scripts/kvm-runner.sh $@

# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
.PHONY: sync pull push commitall addall
HOST:= $(shell hostname -s)
USER:= $(shell id -un)

sync: commitall pull push
	@echo '<-- ($@)' >&2
pull:
	@echo '--> PULL from GitHub..' >&2
	@git pull
push:
	@echo '--> PUSH to GitHub..' >&2
	@git push
commitall: addall
	@echo '--> COMMIT if differs..' >&2
	@if ! git diff --cached --quiet; then \
			git commit \
					-m "sync [$(USER)@$(HOST)]" \
					-m "$$(git status -s)"; \
		else \
			echo '--- nothing to commit' >&2; \
	fi
addall:
	@echo '--> ADD-ALL..' >&2
	@git add .
