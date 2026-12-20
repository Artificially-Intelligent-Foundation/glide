APP := Glide
BUNDLE := build/$(APP).app

.PHONY: build app run icon clean release test

build:
	swift build

test:
	swift run GlideTestRunner

app:
	./Scripts/make-app.sh

icon:
	mkdir -p Resources
	swift Scripts/make-icon.swift "$(ICON_SRC)" build/icon
	iconutil -c icns build/icon/AppIcon.iconset -o Resources/AppIcon.icns
	cp build/icon/AppIcon.jpg Resources/AppIcon.jpg
	@echo "Resources/AppIcon.icns"

run: app
	open $(BUNDLE)

release:
	CONFIG=release ./Scripts/make-app.sh

clean:
	rm -rf .build build
