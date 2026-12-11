cask "wideawake" do
  version "@VERSION@"
  sha256 "@SHA256@"

  url "https://github.com/onlyoneaman/wideawake/releases/download/v#{version}/WideAwake-#{version}.dmg"
  name "Wide Awake"
  desc "Menu bar and command-line tool to prevent sleep"
  homepage "https://builders.tinkererslabs.com/wideawake/"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "Wide Awake.app"
  binary "#{appdir}/Wide Awake.app/Contents/Helpers/wideawake"

  uninstall quit: "ai.amankumar.wideawake"

  zap trash: [
    "~/Library/Caches/ai.amankumar.wideawake",
    "~/Library/Containers/ai.amankumar.wideawake",
    "~/Library/Group Containers/2NFSJ4RCQB.ai.amankumar.wideawake",
    "~/Library/HTTPStorages/ai.amankumar.wideawake",
    "~/Library/Preferences/ai.amankumar.wideawake.plist",
  ]
end
