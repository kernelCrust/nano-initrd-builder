DEBUG ?= 0
ifeq ($(DEBUG),1)
	log = >&2
else
	log = >/dev/null
endif
# # # # # # # # # # # # # # # # # # # # # # # #

export
-include .ENV

WORKDIR=./work-dir
ROOTFS=$(WORKDIR)/rootfs
INIT_SCRIPT=$(ROOTFS)/init
INITRD_IMG=$(PWD)/$(WORKDIR)/initrd.img
MOD_LIST=assets/modules.list

# # # # # # # # # # # # # # # # # # # # # # # #
dev:
	@vim Makefile
# # # # # # # # # # # # # # # # # # # # # # # #
all: clean $(INITRD_IMG)
	@$(log) echo '<-- ($@)'

$(INITRD_IMG): initrd-content
	@cd $(ROOTFS) && find . | cpio -o -V -H newc --owner=0:0 | \
		zstd -T0 -19 > $(INITRD_IMG)
		@#zstd -T0 -19 > $(INITRD_IMG)
		@#pigz -9 > $(INITRD_IMG)
		@#xz -T0 -6 --check=crc32 > $(INITRD_IMG)
	@$(log) echo '<-- ($@)'

initrd-content: lib-link init-scripts reinstall-busybox reinstall-modules
	@$(log) cp -frv assets/rootfs-overlay/. $(ROOTFS)/
	@$(log) echo '<-- ($@)'

lib-link: $(ROOTFS)
	@$(log) mkdir -pv $(ROOTFS)/usr/lib
	@cd $(ROOTFS) && \
		$(log) ln -srfv ./usr/lib 
	@$(log) echo '<-- ($@)'

reinstall-busybox: $(ROOTFS) $(BUSYBOX)
	@$(log) mkdir -pv $(ROOTFS)/bin
	@$(log) rm -vf $(ROOTFS)/bin/*
	@$(log) cp -v $(BUSYBOX) $(ROOTFS)/bin/busybox.main
	@$(log) echo '--> ($@) install..'
	@cd $(ROOTFS)/bin/ && \
		for app in $$(./busybox.main --list); do \
			ln -sf busybox.main $$app; \
		done
	@$(log) echo '<-- ($@)'

reinstall-modules: $(ROOTFS) reinstall-busybox
	@$(log) rm -vrf $(MODULES_ROOT)
	@$(log) echo '--> ($@) install..'
	@./scripts/mod2deps.sh < $(MOD_LIST) | xargs -r $(log) cp -v --parents -t $(ROOTFS)
	@find "$(ROOTFS)/lib/modules" -type f -name '*.ko.xz'  -exec xz -d {} +
	@find "$(ROOTFS)/lib/modules" -type f -name '*.ko.zst' -exec zstd -d --rm {} +
	@find "$(ROOTFS)/lib/modules" -type f -name '*.ko.gz'  -exec gzip -d {} +
	@find "$(ROOTFS)/lib/modules" -type f -name '*.ko' -exec strip --strip-unneeded {} +
	@cd $(ROOTFS)/ && ./bin/depmod -b . $(KERNEL_VER)
	@$(log) echo '<-- ($@)'

init-scripts: $(ROOTFS)
	@$(log) cp -v assets/init $(ROOTFS)
	@chmod +x $(ROOTFS)/init
	@$(log) mkdir -pv $(ROOTFS)/init-scripts
	@$(log) cp -v assets/init-scripts/* $(ROOTFS)/init-scripts/
	@chmod +x $(ROOTFS)/init-scripts/*
	@$(log) echo '<-- ($@)'

$(ROOTFS):
	@$(log) mkdir -pv $(ROOTFS)
	@$(log) echo '<-- ($@)'

# # # # # # # # # # # # # # # # # # # # # # # #
clean:
	@$(log) rm -fvr $(WORKDIR)
	@$(log) echo '<-- ($@)'

# # # # # # # # # # # # # # # # # # # # # # # #
kvm kvm.shell kvm.ttyS0 kvm.nvme kvm.ahci kvm.normal kvm.alt_live kvm.label kvm.normal.label kvm.normal.uuid microvm:
	@scripts/kvm-runner.sh $@

# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
.PHONY: sync pull push commitall addall
HOST:= $(shell hostname -s)
USER:= $(shell id -un)

sync: commitall pull push
	@$(log) echo '<-- ($@)'
pull:
	@$(log) echo '--> PULL from GitHub..'
	@git pull
push:
	@$(log) echo '--> PUSH to GitHub..'
	@git push
commitall: addall
	@$(log) echo '--> COMMIT if differs..'
	@if ! git diff --cached --quiet; then \
			git commit \
					-m "sync [$(USER)@$(HOST)]" \
					-m "$$(git status -s)"; \
		else \
			$(log) echo '--- nothing to commit'; \
	fi
addall:
	@$(log) echo '--> ADD-ALL..'
	@git add .
