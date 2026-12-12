.PHONY: app run install test clean

app:
	./scripts/build-app.sh

run: app
	-pkill -x TileTok && sleep 1
	open build/TileTok.app

install: app
	-pkill -x TileTok && sleep 1
	rm -rf /Applications/TileTok.app
	cp -R build/TileTok.app /Applications/TileTok.app
	open /Applications/TileTok.app

test:
	swift test

clean:
	rm -rf .build build
