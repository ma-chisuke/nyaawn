#!/bin/sh
# Builds the files of a release into a folder (default: out/release):
#   nyaawn-macos.tar.gz         the executable for Apple silicon and Intel in one file, and the license
#   nyaawn-macos.tar.gz.sha256  its SHA-256 hash, as `shasum -c` reads it
#   nyaawn.rb                   the Homebrew formula for this release, to copy into the tap
# It needs the Swift toolchain, and no Xcode. It does not tag, upload, or publish anything.
set -eu
cd "$(dirname "$0")/.."
out=${1:-out/release}
# The oldest macOS that the app runs on. Keep it in step with `platforms` in Package.swift.
min=13.0

rm -rf "$out"
mkdir -p "$out/files"
slices=
for arch in arm64 x86_64; do
  swift build -c release --product nyaawn --triple "$arch-apple-macosx$min" --scratch-path ".build/release-$arch"
  bin=$(swift build -c release --triple "$arch-apple-macosx$min" --scratch-path ".build/release-$arch" --show-bin-path)
  slices="$slices $bin/nyaawn"
done
# shellcheck disable=SC2086
lipo -create -output "$out/files/nyaawn" $slices
# Each half has the signature that the linker gave it. Sign the whole file again, ad hoc, so that it is valid as one,
# under the identifier that a build has.
codesign --force --sign - --identifier nyaawn "$out/files/nyaawn"
cp LICENSE "$out/files/"

[ "$(lipo -archs "$out/files/nyaawn")" = "x86_64 arm64" ] || { echo "release: the executable does not hold both architectures" >&2; exit 1; }
version=$("$out/files/nyaawn" --version | cut -d' ' -f2)
# Run the Intel half too, where this Mac can.
if [ "$(uname -m)" = arm64 ] && arch -x86_64 /usr/bin/true 2>/dev/null; then
  [ "$(arch -x86_64 "$out/files/nyaawn" --version)" = "nyaawn $version" ] || { echo "release: the Intel half does not run" >&2; exit 1; }
fi

# COPYFILE_DISABLE keeps the "._" files of macOS out of the archive.
COPYFILE_DISABLE=1 tar -czf "$out/nyaawn-macos.tar.gz" -C "$out/files" nyaawn LICENSE
(cd "$out" && shasum -a 256 nyaawn-macos.tar.gz > nyaawn-macos.tar.gz.sha256)
sha=$(cut -d' ' -f1 "$out/nyaawn-macos.tar.gz.sha256")

cat > "$out/nyaawn.rb" <<FORMULA
class Nyaawn < Formula
  desc "Pixel-art cat at the bottom of the screen for each Claude Code session"
  homepage "https://github.com/ma-chisuke/nyaawn"
  url "https://github.com/ma-chisuke/nyaawn/releases/download/v$version/nyaawn-macos.tar.gz"
  version "$version"
  sha256 "$sha"
  license "MIT"

  depends_on macos: :ventura

  def install
    bin.install "nyaawn"
  end

  def caveats
    <<~EOS
      To start the app, start it at each login, and connect Claude Code, run:
        nyaawn install
      The app and the hooks run a copy that this command makes. Run it again after each upgrade.
      Before you uninstall the formula, run:
        nyaawn uninstall
    EOS
  end

  test do
    assert_equal "nyaawn #{version}", shell_output("#{bin}/nyaawn --version").strip
  end
end
FORMULA

echo "nyaawn $version: $out/nyaawn-macos.tar.gz, $out/nyaawn-macos.tar.gz.sha256, $out/nyaawn.rb"
