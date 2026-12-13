# 2021-10-06
all:
	./generate
	sudo ./rskvm me:install

sign:
	@set -e; \
	tag="$$(git tag --sort=-creatordate | head -n 1)"; \
	tmp="$$(mktemp -d)"; \
	trap 'rm -r -- "$$tmp"' EXIT; \
	mkdir -p "$$tmp/src"; \
	git show "$$tag:src/rskvm.sh" > "$$tmp/src/rskvm.sh"; \
	git show "$$tag:generate" > "$$tmp/generate"; \
	(cd "$$tmp" && RSKVM_VERSION="$$tag" bash ./generate); \
	curl -sfL -o "$$tmp/release" "https://github.com/rjsocha/rskvm/releases/download/$$tag/rskvm"; \
	cmp -s "$$tmp/rskvm" "$$tmp/release" || { echo "$$tag: local build differs from the release"; exit 1; }; \
	sed -n 's/^_RSKVM_SIGNER="\(.*\)"$$/\1/p' "$$tmp/src/rskvm.sh" > "$$tmp/signing.pub"; \
	[ -s "$$tmp/signing.pub" ] || { echo "$$tag: no _RSKVM_SIGNER in src/rskvm.sh"; exit 1; }; \
	ssh-keygen -q -Y sign -f "$$tmp/signing.pub" -n rskvm "$$tmp/rskvm"; \
	cp -f "$$tmp/rskvm.sig" rskvm.sig; \
	echo "$$tag: rskvm.sig"

upload-sig: sign
	gh release upload "$$(git tag --sort=-creatordate | head -n 1)" rskvm.sig --clobber

.PHONY: all sign upload-sig
