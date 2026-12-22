.DEFAULT_GOAL := help

PROJECT := SimpleCalendar.xcodeproj
SCHEME := SimpleCalendar
APP_NAME := Calendar
CONFIGURATION ?= Release
OUTPUT_DIR ?= build/release
INSTALL_DIR ?= /Applications
SIGN_IDENTITY ?= -

OUTPUT_PATH := $(abspath $(OUTPUT_DIR))
DERIVED_DATA := $(OUTPUT_PATH)/DerivedData
APP_PATH := $(OUTPUT_PATH)/$(APP_NAME).app
DMG_PATH := $(OUTPUT_PATH)/$(APP_NAME).dmg
SIGNING := CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$(SIGN_IDENTITY)"

.PHONY: app reinstall dmg test size clean-cache clean help

app:
	xcodebuild -project "$(PROJECT)" -scheme "$(SCHEME)" -configuration "$(CONFIGURATION)" \
		-destination 'generic/platform=macOS' -derivedDataPath "$(DERIVED_DATA)" \
		CONFIGURATION_BUILD_DIR="$(OUTPUT_PATH)" $(SIGNING) build
	codesign --verify --strict --verbose=1 "$(APP_PATH)"

reinstall: app
	@set -eu; \
	destination="$(INSTALL_DIR)/$(APP_NAME).app"; \
	stage=$$(mktemp -d "$(INSTALL_DIR)/.calendar-install.XXXXXX"); \
	staged="$$stage/$(APP_NAME).app"; \
	backup="$$stage/previous.app"; \
	installed=0; \
	trap 'if [ "$$installed" -eq 0 ] && [ -e "$$backup" ]; then \
		if [ -e "$$destination" ] || [ -L "$$destination" ] || ! mv "$$backup" "$$destination"; then \
			printf "恢复旧版失败，旧版保存在 %s\n" "$$backup" >&2; exit 1; \
		fi; \
	fi; rm -rf "$$stage"' EXIT; \
	ditto "$(APP_PATH)" "$$staged"; \
	codesign --verify --strict "$$staged"; \
	bundle_id=$$(plutil -extract CFBundleIdentifier raw -o - "$$staged/Contents/Info.plist"); \
	if [ -e "$$destination" ] || [ -L "$$destination" ]; then \
		if [ -L "$$destination" ] || [ "$$(plutil -extract CFBundleIdentifier raw -o - "$$destination/Contents/Info.plist" 2>/dev/null || true)" != "$$bundle_id" ]; then \
			printf '安装路径已被其他应用占用：%s\n' "$$destination" >&2; exit 1; \
		fi; \
	fi; \
	/usr/bin/osascript -l JavaScript \
		-e 'ObjC.import("AppKit");' \
		-e 'function run(argv) {' \
		-e '  function running() { return $$.NSRunningApplication.runningApplicationsWithBundleIdentifier(argv[0]); }' \
		-e '  const apps = running();' \
		-e '  for (let i = 0; i < apps.count; i++) { void apps.objectAtIndex(i).terminate; }' \
		-e '  for (let i = 0; i < 50 && running().count > 0; i++) { delay(0.2); }' \
		-e '  if (running().count > 0) { throw new Error("Calendar 仍在运行，安装已停止。"); }' \
		-e '}' "$$bundle_id"; \
	if [ -e "$$destination" ]; then mv "$$destination" "$$backup"; fi; \
	mv "$$staged" "$$destination"; \
	installed=1; \
	printf '已安装到 %s\n' "$$destination"; \
	if ! /usr/bin/open "$$destination"; then \
		printf 'Calendar 已安装，启动失败：%s\n' "$$destination" >&2; exit 1; \
	fi

dmg: app
	@set -eu; \
	stage=$$(mktemp -d "$(OUTPUT_PATH)/.dmg-stage.XXXXXX"); \
	trap 'rm -rf "$$stage"' EXIT; \
	ditto "$(APP_PATH)" "$$stage/$(APP_NAME).app"; \
	ln -s /Applications "$$stage/Applications"; \
	hdiutil create -ov -format UDZO -volname "$(APP_NAME)" -srcfolder "$$stage" "$(DMG_PATH)"

size:
	@set -eu; \
	report_size() { \
		printf '%s\t' "$$1"; \
		if [ -e "$$2" ] || [ -L "$$2" ]; then du -sh "$$2"; \
		else printf '不存在\t%s\n' "$$2"; fi; \
	}; \
	report_size 'App 产物' "$(APP_PATH)"; \
	report_size 'DMG 产物' "$(DMG_PATH)"; \
	report_size '构建缓存' "$(DERIVED_DATA)"; \
	for cache in "$(CURDIR)/build/DerivedData" "$(CURDIR)"/build/*/DerivedData; do \
		if [ "$$cache" != "$(DERIVED_DATA)" ] && [ -d "$$cache" ]; then report_size '构建缓存' "$$cache"; fi; \
	done; \
	report_size '安装副本' "$(INSTALL_DIR)/$(APP_NAME).app"

clean-cache:
	rm -rf "$(DERIVED_DATA)" "$(CURDIR)/build/DerivedData" "$(CURDIR)"/build/*/DerivedData
	@printf '%s\n' '编译缓存已清理，App 和 DMG 已保留。'

clean:
	@set -eu; \
	case "$(OUTPUT_PATH)" in ""|/|"$(CURDIR)"|"$(HOME)"|"$(INSTALL_DIR)") \
		printf '拒绝清理不安全的输出目录：%s\n' "$(OUTPUT_PATH)" >&2; exit 1 ;; \
	esac; \
	rm -rf "$(CURDIR)/build" "$(OUTPUT_PATH)"
	@printf '%s\n' 'build 和当前 OUTPUT_DIR 已清理，包含其中的 App、DMG 及中间产物；已安装应用不受影响。'

help:
	@printf '%s\n' \
	  'make app / install / dmg / test  编译、安装、打包或测试' \
	  'make size         查看产物、项目构建缓存和安装副本的实际占用' \
	  'make clean-cache  仅清理 DerivedData，保留 App 和 DMG' \
	  'make clean        清空 build 和当前 OUTPUT_DIR，包含所有缓存及产物' \
	  '自定义输出路径时请传入与构建一致的 OUTPUT_DIR；勿与构建同时执行清理'

test:
	xcodebuild -project "$(PROJECT)" -scheme "$(SCHEME)" -configuration Debug \
		-destination 'platform=macOS' -derivedDataPath "$(DERIVED_DATA)" \
		CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- test
