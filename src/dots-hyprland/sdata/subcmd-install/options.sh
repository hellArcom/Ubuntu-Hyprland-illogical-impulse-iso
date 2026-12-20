# Handle args for subcmd: install
# shellcheck shell=bash
showhelp(){
printf "Syntax: $0 install [OPTIONS]...

Copy the illogical-impulse configuration files.

Options for install:
  -h, --help                Print this help message and exit
  -f, --force               Force mode without any confirm
  -F, --firstrun            Act like it is the first run
      --skip-allgreeting    Skip the greeting
      --skip-alldeps        Accepted for compatibility (dependencies are preinstalled)
      --skip-allsetups      Accepted for compatibility (system setup is preinstalled)
      --skip-allfiles       Skip copying configuration files
      --skip-backup         Skip backup of conflicting files
      --skip-quickshell     Skip installing the Quickshell config
      --skip-fish           Skip installing the Fish config
      --skip-hyprland       Skip installing the Hyprland config
      --skip-hyprland-entry Skip installing the entry config for Hyprland
      --skip-fontconfig     Skip installing the fontconfig
      --skip-miscconf       Skip copying other .config entries
${STY_RST}"
}

para=$(getopt \
  -o hfF \
  -l help,force,firstrun,skip-allgreeting,skip-alldeps,skip-allsetups,skip-allfiles,skip-backup,skip-quickshell,skip-fish,skip-hyprland,skip-hyprland-entry,skip-fontconfig,skip-miscconf \
  -n "$0" -- "$@")
[ $? != 0 ] && echo "$0: Error when getopt, please recheck parameters." && exit 1
#####################################################################################
eval set -- "$para"
while true ; do
  case "$1" in
    -h|--help) showhelp; exit;;
    -f|--force) ask=false; shift;;
    -F|--firstrun) INSTALL_FIRSTRUN=true; shift;;
    --skip-allgreeting) SKIP_ALLGREETING=true; shift;;
    --skip-alldeps) SKIP_ALLDEPS=true; shift;;
    --skip-allsetups) SKIP_ALLSETUPS=true; shift;;
    --skip-allfiles) SKIP_ALLFILES=true; shift;;
    --skip-backup) SKIP_BACKUP=true; shift;;
    --skip-quickshell) SKIP_QUICKSHELL=true; shift;;
    --skip-fish) SKIP_FISH=true; shift;;
    --skip-hyprland) SKIP_HYPRLAND=true; shift;;
    --skip-hyprland-entry) SKIP_HYPRLAND_ENTRY=true; shift;;
    --skip-fontconfig) SKIP_FONTCONFIG=true; shift;;
    --skip-miscconf) SKIP_MISCCONF=true; shift;;
    --) shift; break;;
    *) echo -e "$0: Wrong parameters."; exit 1;;
  esac
done
