set -gx ANDROID_HOME $HOME/Android/Sdk
set -gx ANDROID_AVD_HOME $HOME/.config/.android/avd
set -gx GOROOT ~/.go

fish_add_path -p ~/fvm/default/bin
fish_add_path -p $ANDROID_HOME/cmdline-tools/latest/bin
fish_add_path -p $ANDROID_HOME/platform-tools
fish_add_path -p $HOME/.dotnet/tools

mise activate fish | source

source /home/anders/.safe-chain/scripts/init-fish.fish # Safe-chain Fish initialization script
