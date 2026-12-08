APP = dist/Horizon.app
INSTALL = /Applications/Vibecode

test:
	swift test

# SwiftPM builds no app bundles, so the bundle is put together here. Horizon needs no macOS
# permissions, so an ad hoc signature is enough.
app:
	swift build -c release
	rm -rf $(APP) && mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp .build/release/Horizon $(APP)/Contents/MacOS/
	cp Info.plist $(APP)/Contents/
	cp Horizon.icns $(APP)/Contents/Resources/
	codesign --force --sign - $(APP)

# Replaces the installed app and starts it.
run: app
	pkill -x Horizon || true
	while pgrep -qx Horizon; do sleep 0.1; done
	mkdir -p $(INSTALL) && rm -rf $(INSTALL)/Horizon.app && cp -R $(APP) $(INSTALL)/
	open $(INSTALL)/Horizon.app

# A zip of the app to hand on.
zip: app
	cd dist && rm -f Horizon.zip && zip -qry Horizon.zip Horizon.app

# Redraws Horizon.icns from scripts/icon.swift.
icon:
	swift scripts/icon.swift .build/Horizon.iconset
	iconutil -c icns .build/Horizon.iconset -o Horizon.icns

.PHONY: test app run zip icon
