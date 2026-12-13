#!/bin/bash
# Usage:
#
#  rskvm [<options>] [+|-|?]<name>[/<template>][@<host>][:<ram>[:<cpu>]] <...>
#  rskvm --list [<host>|@]                    list VMs
#  rskvm --image-list                         list templates
#  rskvm --image-show [<image>][@<host>]      show a template definition
#  rskvm -c host:<name> address:<fqdn> user:<user>   configure a host
#  rskvm -c list                              list configured hosts
#  rskvm -c show:me                           show the local configuration
#  rskvm -m ...                               configure VM profiles
#  rskvm -g ssh-vm-directory:<path>           configure rskvm
#  rskvm -g default-image:<name>              set the default template
#
#  rskvm me:install | me:update | me:version | me:completion
#
#  rskvm --usage                              full command reference
#
# EOU
#
# Reference:
#
#  rskvm [<options>] <vm-spec> [<vm-spec> ...]
#
#  VM spec:
#
#    [<op>]<name>[/<template>][@<host>][:<ram>[:<cpu>]]
#
#      +name      create and wait for the VM (default when no prefix given)
#      -name      delete
#      ?name      print the IPv4 address
#      ^name      exit code 0 when the VM exists, 1 otherwise
#
#      name       [a-z0-9][a-z0-9-]*[a-z0-9], 2..63 characters
#      template   image name or alias (--image-list), default: default-image
#      host       configured host name, default: local machine
#      ram        MiB, default 2048
#      cpu        vCPU count, default 2
#
#    example: rskvm +web/debian-13@hz:4096:4
#
#  Actions (override the spec prefix):
#
#    --create             create, do not wait for the VM to boot
#    --wait               create and wait for the VM to boot
#    --delete             delete
#    --query              print the IPv4 address
#    --exists             exit code 0 when the VM exists, 1 otherwise
#    --start              start
#    --stop               shutdown via guest agent, then ACPI
#    --console            attach to the serial console
#    --view               attach a graphical viewer
#    --pull               only fetch the template
#    --commit             pull the backing file into the VM disk
#    --protect            deny delete
#    --unprotect          allow delete
#    --hide               hide the VM from --list
#    --unhide             show the VM in --list
#
#  Create options:
#
#    --full               full disk copy instead of a backing file
#    --link               backing file clone, default, cancels --full
#    --nested             expose nested virtualization to the guest
#    --no-boot            leave the VM down after creation
#    --boot               boot after creation, default, cancels --no-boot
#    --no-config          skip cloud config injection
#    --vsock auto|off     vsock device with a CID from libvirt, default auto
#    --uefi               force UEFI firmware
#    --bios               force BIOS firmware
#    --prefer-uefi        UEFI when the template supports it
#    --update             refresh the template catalog locally and on the host
#    --remote-update      refresh the template catalog on the host only
#    --force              allow more than 32 vCPU or 65536 MiB RAM
#    profile:<name>       cloud config profile used for this VM
#
#  Listing:
#
#    rskvm --list [<host>|@]          list VMs (-l), @ covers every host (-l@)
#    rskvm --lq [<host>|@]            the same, machine readable (--lq@)
#    rskvm --image-list               list templates
#    rskvm --image-show [<image>][@<host>]   template definition for the host arch
#    rskvm --image-update             refresh the template catalog
#    rskvm --image-used               templates currently in use
#    rskvm --image-unused [--purge]   unused templates, --purge removes them
#
#  Global options:
#
#    --verbose            verbose output (-v)
#    --explain            print the virt-install command line
#    domain:<zone>        override the VM domain for this run
#    plotka:<server>      override the plotka server for this run
#    --help               this help (-h)
#
#  Host configuration:
#
#    rskvm -c me:<name>                     name of this machine
#    rskvm -c host:<name> address:<fqdn> [user:<user>] [port:<22>] [arch:<arch>]
#    rskvm -c -host:<name>                  drop a host
#    rskvm -c host:<name> show              show the host configuration
#    rskvm -c show:me                       show the local configuration
#    rskvm -c host:<name> show:<key>        print a single key
#    rskvm -c host:<name> info              host resources, local when no host
#    rskvm -c host:<name> ssh [<args>]      ssh to the host
#    rskvm -c host:<name> +key[:<file>]     ssh key for the host (-key drops)
#    rskvm -c host:<name> +auth:key|agent   authentication method
#    rskvm -c host:<name> +plotka[:<srv>]   register VMs in plotka (-plotka off)
#    rskvm -c host:me +plotka[:<srv>]       the same for the local machine
#    rskvm -c bridge:<name>                 libvirt bridge
#    rskvm -c domain:<zone>                 VM domain, default: vm
#    rskvm -c mode:host|client              whether this machine runs VMs
#    rskvm -c list                          list configured hosts
#
#  VM profile configuration:
#
#    rskvm -m profile:<name>                profile for the following options
#    rskvm -m -profile:<name>               drop a profile
#    rskvm -m active                        make the profile the default one
#    rskvm -m +user:<user>@[<pass>|?]       add a user, ? asks for the password
#    rskvm -m -user:<user>                  drop a user
#    rskvm -m +group:<group>@<user>         add the user to a group
#    rskvm -m -group:<group>@<user>         drop the user from a group
#    rskvm -m +ssh-key:<user>@<file>        authorize an ssh public key
#    rskvm -m -ssh-key:<user>[@<hash>]      drop one key, or all keys of a user
#    rskvm -m generate-ssh-keys:on|off      generate host keys inside the VM
#    rskvm -m list|show|get                 list profiles, show or dump one
#    rskvm -m push:<host>                   copy the profile to a host
#
#  rskvm configuration:
#
#    rskvm -g ssh-vm-directory:<path>       ~/.ssh/<path> for VM ssh entries
#    rskvm -g default-image:<name>          template used when none is given
#
#  Self management:
#
#    rskvm me:install                       install into /usr/bin/rskvm
#    rskvm me:update                        update from the GitHub release
#    rskvm me:version                       print the version
#    rskvm me:completion                    print the bash completion script
#
#  Basic setup:
#
#    rskvm -c me:<name>
#    rskvm -c bridge:<name> domain:<zone>
#    rskvm -g ssh-vm-directory:<path>
#    source <(rskvm me:completion)
#
# EOR
set -eE

export ME=rskvm
export NSURI="http://rskvm.socha.it/"
export PREFERED_TEMPLATE=(debian-13)
export DEFAULT_RAM=2048
export DEFAULT_CPU=2
export LIBVIRT_DEFAULT_URI="qemu:///system"
export KVMREPO="http://image.vm.socha.it"
export ZT_API="https://my.zerotier.com/api/v1"
export IS_REMOTE=0
export COLOR="${COLOR:-yes}"
export PLOTKA_DEFAULT="10.53.53.53"
_RSKVM_SIGNER="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILfWnf2l8r4MBD1t4Rnk3fF9BGDtA+LubieHdJSa5e6n"
PLOTKA_SERVER=""
# VM domain (bare zone, without a leading dot). Default ".vm"; the dot is added
# by _fqdn() only when the domain is non-empty. Overridable via `domain:<zone>`.
DOMAIN="vm"
RSKVM_ARCH="$(uname -m)"
EXPLAIN=0
CURL_TIMEOUT=10

_trap_error() {
local frame=0 LINE SUB FILE
  while read LINE SUB FILE < <(caller "$frame")
  do
    if [[ ${frame} -eq 0 ]]
    then
      _printf "{G}%s{N} @ {R}%s{N} return code was {Y}%s\n" "${SUB}" "${LINE}" "$1" || true
    else
      _printf "%-${frame}s{G}%s{N} @ {R}%s{N}\n" "" "${SUB}" "${LINE}" || true
    fi
    ((frame++)) || true
  done
}

_verbose_printf() {
  if [[ $VERBOSE -eq 1 ]]
  then
    _printf "$@"
  fi
}

_print_line() {
  if [[ -t 1 ]]
  then
    echo $@
  else
    echo -n $@
  fi
}

# example: _printf "{R}RED {B}BLUE {G}GREEN {Y}YELLOW {N}NEUTRAL"
_printf() {
local _text
  if [[ -z $1 ]]
  then
    set -- "\n"
  fi
  if [[ $COLOR == "no" ]]
  then
    local _RED=''
    local _GREEN=''
    local _YELLOW=''
    local _BLUE=''
    local _MAGENTA=''
    local _CYAN=''
    local _NEUTRAL=''
    local _BOLD=''
    local _UNDERLINE=''
    local _BLINK=''
  else
    local _RED='\e[31m'
    local _GREEN='\e[32m'
    local _YELLOW='\e[33m'
    local _BLUE='\e[34m'
    local _MAGENTA='\e[35m'
    local _CYAN='\e[36m'
    local _NEUTRAL='\e[0m'
    local _BOLD='\e[1m'
    local _UNDERLINE='\e[4m'
    local _BLINK='\e[5m'
  fi
  _text="$1"
  shift
  if [[ $_text =~ \{N\}$ ]]
  then
   _text="${_text%\{N\}}"
  else
   _text="${_text}{N}"
  fi
  _text="${_text//\{G\}/$_GREEN}"
  _text="${_text//\{B\}/$_BLUE}"
  _text="${_text//\{Y\}/$_YELLOW}"
  _text="${_text//\{R\}/$_RED}"
  _text="${_text//\{C\}/$_CYAN}"
  _text="${_text//\{M\}/$_MAGENTA}"
  _text="${_text//\{\*\}/$_BOLD}"
  _text="${_text//\{\_\}/$_UNDERLINE}"
  _text="${_text//\{\+\}/$_BLINK}"
  _text="${_text//\{N\}/$_NEUTRAL}"
  printf "$_text" "$@"
}

_abort_script() {
local _f=$1
  shift
  _printf "{R}ERROR({Y}%s{R}){N}: ${_f}\n" "$(_who_am_i)" $@
  exit 1
}

_check_var() {
local be_quiet=0
  if [[ $1 == "-q" ]]
  then
    shift
    be_quiet=1
  fi
  if [[ -z ${!1} ]]
  then
   _abort_script "missing environment variable {G}${1}"
  fi
  if [[ $be_quiet -eq 0 ]]
  then
    _printf "{Y}Checking environment variable {C}$1{N}: {G}OK\n"
  fi
}

_realpath() {
local _v="$1"
  _v="${_v/#\~/$HOME}"
  if [[ -f ${_v} ]]
  then
    echo "${_v}"
    return 0
  fi
  return 1
}

_usage() {
local _me=$(realpath -eq $0)
  _printf "{Y}{N}"
  sed -n '/^# Usage/,${p;/^# EOU/q}' "${_me}" | head -q -n-1 | sed "s/^#//"
  _printf "{N}{N}"
}

_reference() {
local _me=$(realpath -eq $0)
  _printf "{Y}{N}"
  sed -n '/^# Reference/,${p;/^# EOR/q}' "${_me}" | head -q -n-1 | sed "s/^#//"
  _printf "{N}{N}"
}

_config_rm() {
local _path="$1"
  if [[ ${_path:0:1} != "/" ]]
  then
    _path="/${_path}"
  fi
  if [[ ${_path} == "/" ]]
  then
    return 0
  fi
  if [[ -d ${CONFIG}${_path} ]]
  then
    rm -rf "${CONFIG}${_path}"
  elif [[ -f ${CONFIG}${_path} ]]
  then
    rm -f "${CONFIG}${_path}"
  fi
}

_config_get() {
local _path="$1"
  if [[ ${_path:0:1} != "/" ]]
  then
    _path="/${_path}"
  fi
  if [[ -f ${CONFIG}${_path} ]]
  then
    if [[ "${2}" != "check" ]]
    then
     head -n 1 2>/dev/null "${CONFIG}${_path}" || return 1
    fi
    return 0
  fi
  return 1
}

# src
# dst
_config_link() {
local _src="$1" _dst="$2" _sub _src_path="" _dst_path=""
  shift 2
  if [[ $_src =~ / ]]
  then
    while [[ ${_src} =~ / ]]
    do
      _sub="${_src%%/*}"
      _src="${_src#*/}"
      if [[ -z ${_sub} ]]
      then
        continue
      fi
      _src_path="${_src_path}/${_sub}"
    done
  fi
  if [[ $_dst =~ / ]]
  then
    while [[ ${_dst} =~ / ]]
    do
      _sub="${_dst%%/*}"
      _dst="${_dst#*/}"
      if [[ -z ${_sub} ]]
      then
        continue
      fi
      _dst_path="${_dst_path}/${_sub}"
    done
  fi
  if [[ -L ${CONFIG}${_dst_path}/${_dst} ]] || [[ ! -e ${CONFIG}${_dst_path}/${_dst} ]]
  then
    if [[ ! -d ${CONFIG}${_dst_path} ]]
    then
      mkdir -p "${CONFIG}${_dst_path}"
    fi
    ln -srnf "${CONFIG}${_src_path}/${_src}" "${CONFIG}${_dst_path}/${_dst}"
  fi
}

_config_put() {
local _path="$1" _sub _full=""
  shift
  if [[ $_path =~ / ]]
  then
    while [[ ${_path} =~ / ]]
    do
      _sub="${_path%%/*}"
      _path="${_path#*/}"
      if [[ -z ${_sub} ]]
      then
        continue
      fi
      _full="${_full}/${_sub}"
      if [[ ! -d "${CONFIG}${_full}" ]]
      then
        mkdir -p "${CONFIG}${_full}"
      fi
    done
  fi
  if [[ -n ${_path} ]]
  then
    echo -n "$@"  > "${CONFIG}$_full/${_path}"
  fi
}

# $1 - root, [$2 - type: key or tree]
_config_find_all() {
local _path=$1 _type=$2 _key
    if [[ ${_path:0:1} != "/" ]]
    then
        _path="/${_path}"
    fi
    if [[ ${_type} != "key" ]]
    then
      _type="tree"
    fi
    if [[ -d ${CONFIG}${_path} ]]
    then
      for _key in $(find "${CONFIG}${_path}" -mindepth 1 -maxdepth 1 -printf "%f\n")
      do
        if [[ ${_type} == "tree" ]] && [[ -d ${CONFIG}${_path}/${_key} ]]
        then
          echo "${_key}"
        elif [[ ${_type} == "key" ]] && [[ -f ${CONFIG}${_path}/${_key} ]]
        then
         echo "${_key}"
        fi
      done
    fi
}

_verify_hostname() {
  if [[ ${1} =~ ^(([a-zA-Z0-9]|[a-zA-Z0-9][a-zA-Z0-9\-]*[a-zA-Z0-9])\.)*([A-Za-z0-9]|[A-Za-z0-9][A-Za-z0-9\-]*[A-Za-z0-9])$ ]]; then
    return 0
  fi
  return 1
}

_verify_name() {
  if [[ ${1} =~ ^[a-z][a-z0-9.-]*[a-z0-9]$ ]]; then
    return 0
  fi
  return 1
}

_require_runtime() {
  if [[ -n ${_runtime[$1]} ]]; then
    return 0
  fi
  return 1
}

_config_ready() {
  _check_var -q CONFIG
  if [[ ! -d $CONFIG ]]
  then
    mkdir -p -m 0700 "$CONFIG"
    if [[ ! -d $CONFIG ]]
    then
      _abort_script "unable to create config directory at {G}${CONFIG}"
    fi
  fi
}

_config_host_add() {
  if [[ -n $1 ]]
  then
    if _verify_hostname "$1"
    then
      _config_put "host/${1}/"
      if ! _config_get "host/${1}/address" check
      then
        _config_put "host/${1}/address" "${1}"
      fi
      if ! _config_get "host/${1}/silent" check
      then
        _config_put "host/${1}/silent" "true"
      fi
      if ! _config_get "host/${1}/plotka" check; then
        _config_put "host/${1}/plotka" "${PLOTKA_DEFAULT}"
      fi
      _runtime[host]="${1}"
    else
      _abort_script "incorrect hostname {G}%s" "${1}"
    fi
  else
    _abort_script "missing hostname for {G}-c host:<name>{N}"
  fi
}

_config_host_auth() {
  if [[ -n $1 ]]
  then
    case "${1,,}" in
      agent)
        _config_put "host/${_runtime[host]}/auth" "agent"
        ;;
      key)
        _config_put "host/${_runtime[host]}/auth" "key"
        ;;
      *)
        _abort_script "incorrect auth type {G}%s" "${1}"
    esac
  else
    _abort_script "missing auth type for {G}-c auth:<key|agent>{N}"
  fi
}

_config_host_address() {
  if [[ -n $1 ]]
  then
    if _verify_hostname "$1"
    then
      _config_put "host/${_runtime[host]}/address" "${1}"
    else
      _abort_script "incorrect hostname {G}%s" "${1}"
    fi
  else
    _config_rm "host/${_runtime[host]}/address"
  fi
}

_config_host_user() {
local _val
  if [[ -n $1 ]]
  then
    _config_put "host/${_runtime[host]}/user" "${1}"
  else
    _config_rm "host/${_runtime[host]}/user"
  fi
}

_config_host_arch() {
  if [[ -n ${1-} ]]; then
    _config_put "host/${_runtime[host]}/arch" "${1}"
  else
    _config_rm "host/${_runtime[host]}/arch"
  fi
}

_config_host_plotka() {
local _key
  # "me" targets the local host config, which lives in the global config/
  # namespace; any other host uses its /host/<name>/ entry.
  if [[ ${_runtime[host]} == "me" ]]; then
    _key="config/plotka"
  else
    _key="host/${_runtime[host]}/plotka"
  fi
  if [[ -n ${1-} ]]; then
    _config_put "${_key}" "${1}"
  else
    _config_rm "${_key}"
  fi
}

_config_host_port() {
local _val
  if [[ -n $1 ]]
  then
    if [[ ${1} =~ ^[0-9]+$ ]] && [[ ${1} -ge 1 ]] && [[ ${1} -le 65535 ]]
    then
      _config_put "host/${_runtime[host]}/port" "${1}"
    else
      _abort_script "incorrect host {G}port{N} number: {Y}%s" "${1}"
    fi
  else
    _config_rm "host/${_runtime[host]}/port"
  fi
}

_config_host_key() {
local _val
  if [[ -n $1 ]]
  then
    if _val=$(_realpath "${1}")
    then
      _config_put "host/${_runtime[host]}/key" "${1}"
    else
      _abort_script "missing key file {G}%s" "${1}"
    fi
  else
    _config_rm "host/${_runtime[host]}/key"
  fi
}

_config_host_select() {
  if [[ -n $1 ]]
  then
    if _verify_hostname "$1"
    then
      if [[ ${1} == $(_who_am_i) ]]
      then
        _runtime[host]="me"
        return 0
      fi
      if [[ ! -d ${CONFIG}/host/${1} ]]
      then
        _abort_script "unknown host {G}%s{N}, add it with {G}-c +host:%s" "${1}" "${1}"
      fi
      _runtime[host]="${1}"
    else
      _abort_script "incorrect hostname {G}%s" "${1}"
    fi
  else
    _abort_script "missing hostname for {G}-c host:<name>{N}"
  fi
}

_config_host_rm() {
  if [[ -n $1 ]]
  then
    if _verify_hostname "$1"
    then
      _config_rm "host/${1}/"
    else
      _abort_script "incorrect hostname {G}%s" "${1}"
    fi
  else
    _abort_script "missing hostname for {G}-c host:<name>{N}"
  fi
}

_config_get_host() {
local _host="$1" _val=""
  if _val=$(_config_get /host/${_host}/address)
  then
    if [[ -n ${_val} ]]
    then
      echo "${_val}"
      return 0
    fi
  fi
  echo "${_host}"
}

_config_host_list() {
local _me _val
  if ! _val=$(_config_get "config/mode") || [[ ${_val} != "client" ]]
  then
    _me="$(_who_am_i)"
    if [[ -t 1 ]]
    then
      _printf "{Y}%s\n" "${_me}"
    else
      printf -- "%s\n" "${_me}"
    fi
  fi
  _config_find_all host tree | sort | grep -v "^${_me}$" || true
}

_config_host_show_key() {
local _host="${_runtime[host]}" _val=""
  if [[ ${_host} == "me" ]]
  then
    if [[ ${1} == "address" ]]
    then
      echo -n "localhost"
      return 0
    fi
    if _val=$(_config_get "/config/${1}")
    then
      echo -n "$_val"
    fi
    return 0
  fi
  if _val=$(_config_get "/host/${_host}/${1}")
  then
    echo -n "$_val"
  fi
}

_config_host_show() {
local _host="${_runtime[host]}" _val="" _w=-8
  if _val=$(_config_get /host/${_host}/address)
  then
    _printf "{G}%${_w}s {N}%s\n" "ADDRESS:" "$_val"
  else
    _printf "{G}%${_w}s {N}%s\n" "ADDRESS:" "$_host"
  fi
  if _val=$(_config_get /host/${_host}/user)
  then
    _printf "{G}%${_w}s {N}%s\n" "USER:" "$_val"
  else
    _printf "{G}%${_w}s {N}$USER\n" "USER:"
  fi
  if _val=$(_config_get /host/${_host}/port)
  then
    _printf "{G}%${_w}s {N}%s\n" "PORT:" "$_val"
  else
    _printf "{G}%${_w}s {N}22\n" "PORT:"
  fi
  if _val=$(_config_get /host/${_host}/bridge)
  then
    _printf "{G}%${_w}s {N}%s\n" "BRIDGE:" "$_val"
  fi
  if _val=$(_config_get /host/${_host}/plotka)
  then
    _printf "{G}%${_w}s {N}%s\n" "PLOTKA:" "$_val"
  fi
  if _val=$(_config_get /host/${_host}/arch)
  then
    _printf "{G}%${_w}s {N}%s\n" "ARCH:" "$_val"
  else
    _printf "{G}%${_w}s {N}%s\n" "ARCH:" "${RSKVM_ARCH}"
  fi
  if _val=$(_config_get /host/${_host}/auth)
  then
    _printf "{G}%${_w}s {N}%s\n" "AUTH:" "$_val"
  else
    _printf "{G}%${_w}s {N}agent\n" "AUTH:"
  fi
  if [[ ${_val} == "key" ]]
  then
    if _val=$(_config_get /host/${_host}/key)
    then
      _printf "{G}%${_w}s {N}%s\n" "KEY:" "$_val"
    fi
  fi
  if _val=$(_config_get /host/${_host}/subnet)
  then
    _printf "{G}%${_w}s {N}%s\n" "SUBNET:" "$_val"
  elif _val=$(_config_get /host/${_host}/zt_subnet)
  then
    _printf "{G}%${_w}s {N}%s\n" "SUBNET:" "$_val"
  fi
  if _val=$(_config_get /host/${_host}/overlay/zt/network)
  then
    _printf "{G}%${_w}s {N}%s\n" "ZT NET:" "$_val"
  fi
  if _val=$(_config_get /host/${_host}/overlay/zt/node)
  then
    _printf "{G}%${_w}s {N}%s\n" "ZT NODE:" "$_val"
  elif _val=$(_config_get /host/${_host}/zt)
  then
    _printf "{G}%${_w}s {N}%s\n" "ZT NODE:" "$_val"
  fi
  if _val=$(_config_get /host/${_host}/overlay/zt/address)
  then
    _printf "{G}%${_w}s {N}%s\n" "ZT IP:" "$_val"
  elif _val=$(_config_get /host/${_host}/zt_address)
  then
    _printf "{G}%${_w}s {N}%s\n" "ZT IP:" "$_val"
  fi
  #if _val=$(_config_get /host/${_host}/silent)
  #then
  #  if [[ ${_val} != "true" ]]
  #  then
  #    _val="false"
  #  fi
  #  _printf "{G}%${_w}s {N}%s\n" "SILENT:" "$_val"
  #fi
}

# Show the local host config, i.e. the global config/ namespace (host:me).
_config_me_show() {
local _val="" _w=-18
  if _val=$(_config_get config/me)
  then
    _printf "{G}%${_w}s {N}%s\n" "ME:" "$_val"
  else
    _printf "{G}%${_w}s {N}%s\n" "ME:" "$(_who_am_i)"
  fi
  if _val=$(_config_get config/bridge)
  then
    _printf "{G}%${_w}s {N}%s\n" "BRIDGE:" "$_val"
  else
    _printf "{G}%${_w}s {N}{Y}(auto)\n" "BRIDGE:"
  fi
  if _val=$(_config_get config/domain)
  then
    _printf "{G}%${_w}s {N}%s\n" "DOMAIN:" "$_val"
  else
    _printf "{G}%${_w}s {N}vm\n" "DOMAIN:"
  fi
  if _val=$(_config_get config/plotka)
  then
    _printf "{G}%${_w}s {N}%s\n" "PLOTKA:" "$_val"
  else
    _printf "{G}%${_w}s {N}{Y}(off)\n" "PLOTKA:"
  fi
  if _val=$(_config_get config/ssh-vm-directory)
  then
    _printf "{G}%${_w}s {N}%s\n" "SSH-VM-DIRECTORY:" "$_val"
  else
    _printf "{G}%${_w}s {N}{Y}(unset)\n" "SSH-VM-DIRECTORY:"
  fi
  if _val=$(_config_get config/default-image)
  then
    _printf "{G}%${_w}s {N}%s\n" "DEFAULT-IMAGE:" "$_val"
  else
    _printf "{G}%${_w}s {N}{Y}(unset)\n" "DEFAULT-IMAGE:"
  fi
  if _val=$(_config_get config/mode)
  then
    _printf "{G}%${_w}s {N}%s\n" "MODE:" "$_val"
  else
    _printf "{G}%${_w}s {N}host\n" "MODE:"
  fi
}

_config_vm_ssh_key_rm() {
local _uinfo="$1" _user _key
  if [[ ${_uinfo} =~ @ ]]
  then
    _user="${_uinfo%@*}"
    _key="${_uinfo#*@}"
  else
    _abort_script "wrong key specified.."
  fi
  if [[ -n ${_key} ]]
  then
    _key="${_key/\//@}"
    _config_rm "vm/profile/${_runtime[profile]}/ssh-key/${_user}/${_key}"
  else
    _config_rm "vm/profile/${_runtime[profile]}/ssh-key/${_user}"
  fi
}

_config_vm_profile_list() {
  _config_find_all vm/profile tree
}

_config_vm_profile_show() {
local  _u _g _val _tmp _ssh _type _hash _comment _from
  _printf "{G}%s {N}{R}%s\n" "PROFILE:" "${_runtime[profile]}"

  # max text width
  _tmp=0
  if [[ -n $(_config_find_all "vm/profile/${_runtime[profile]}/group/" tree) ]]
  then
    for _g in $(_config_find_all "vm/profile/${_runtime[profile]}/group/" tree)
    do
      if [[ ${_tmp} -lt ${#_g} ]]
      then
        _tmp="${#_g}"
      fi
    done
  fi
  if [[ -n $(_config_find_all "vm/profile/${_runtime[profile]}/user/" key) ]]
  then
    for _u in $(_config_find_all "vm/profile/${_runtime[profile]}/user/" key)
    do
      if [[ ${_tmp} -lt ${#_u} ]]
      then
        _tmp="${#_u}"
      fi
    done
  fi
  if [[ -n $(_config_find_all "vm/profile/${_runtime[profile]}/ssh-key/" tree) ]]
  then
    for _u in $(_config_find_all "vm/profile/${_runtime[profile]}/ssh-key/" tree)
    do
      if [[ ${_tmp} -lt ${#_u} ]]
      then
        _tmp="${#_u}"
      fi
    done
  fi

  # show
  if [[ -n $(_config_find_all "vm/profile/${_runtime[profile]}/user/" key) ]]
  then
    _printf "{G}%s\n" "USER:"
    for _u in $(_config_find_all "vm/profile/${_runtime[profile]}/user/" key)
    do
      if [[ -n $(_config_get "vm/profile/${_runtime[profile]}/user/${_u}") ]]
      then
        _printf "  {N}{*}%${_tmp}s{N}{Y}*\n" "${_u}"
      else
        _printf "  {N}%${_tmp}s\n" "${_u}"
      fi
    done
  fi
  if [[ -n $(_config_find_all "vm/profile/${_runtime[profile]}/group/" tree) ]]
  then
    _printf "{G}%s\n" "GROUP:"
    for _g in $(_config_find_all "vm/profile/${_runtime[profile]}/group/" tree)
    do
      _printf "  {N}%${_tmp}s " "${_g}"
      _val=0
      for _u in $(_config_find_all "vm/profile/${_runtime[profile]}/group/${_g}" key)
      do
        if [[ ${_val} -eq 0 ]]
        then
          _printf "{Y}%s" "${_u}"
        else
          _printf ", {Y}%s" "${_u}"
        fi
        ((_val++)) || true
      done
      _printf "\n"
    done
  fi
  if [[ -n $(_config_find_all "vm/profile/${_runtime[profile]}/ssh-key/" tree) ]]
  then
    _printf "{G}%s\n" "SSH KEYS:"
    for _u in $(_config_find_all "vm/profile/${_runtime[profile]}/ssh-key/" tree)
    do
      _printf "  {N}%${_tmp}s\n" "${_u}"
      for _hash in $(_config_find_all "vm/profile/${_runtime[profile]}/ssh-key/${_u}" tree)
      do
        _printf "  {N}%${_tmp}s{Y}%s" " " "${_hash/@/\/}"
        _comment=$(_config_get "vm/profile/${_runtime[profile]}/ssh-key/${_u}/${_hash}/comment") || true
        _from=$(_config_get "vm/profile/${_runtime[profile]}/ssh-key/${_u}/${_hash}/from") || true
        _type=$(_config_get "vm/profile/${_runtime[profile]}/ssh-key/${_u}/${_hash}/type") || true
        _printf " {C}(%s / %s / %s)\n" "$_from" "${_type}" "${_comment}"
      done
    done
  fi
  _printf "{G}%s" "GENERATE SSH KEYS:"
  if [[ -n $(_config_get "vm/profile/${_runtime[profile]}/generate-ssh-keys") ]]
  then
    _printf " {Y}%s\n" "ON"
  else
    _printf " {Y}%s\n" "OFF"
  fi
  return 0
}

_config_vm_profile_get() {
local _u _p _g _connfig _val _tmp _ssh _type _hash _comment _from _key
  _config="dmi-spark::"
  if [[ -n $(_config_find_all "vm/profile/${_runtime[profile]}/user/" key) ]]; then
    for _u in $(_config_find_all "vm/profile/${_runtime[profile]}/user/" key); do
      _p=$(_config_get "vm/profile/${_runtime[profile]}/user/${_u}")
      if [[ -n ${_p} ]]; then
        _config="${_config}!u:${_u}@${_p}"
      else
        _config="${_config}!u:${_u}"
      fi
    done
  fi
  if [[ -n $(_config_find_all "vm/profile/${_runtime[profile]}/group/" tree) ]]
  then
    for _g in $(_config_find_all "vm/profile/${_runtime[profile]}/group/" tree)
    do
      for _u in $(_config_find_all "vm/profile/${_runtime[profile]}/group/${_g}" key)
      do
        _config="${_config}!g:${_u}@${_g}"
      done
    done
  fi
  if [[ -n $(_config_find_all "vm/profile/${_runtime[profile]}/ssh-key/" tree) ]]
  then
    for _u in $(_config_find_all "vm/profile/${_runtime[profile]}/ssh-key/" tree)
    do
      _key=$(for _hash in $(_config_find_all "vm/profile/${_runtime[profile]}/ssh-key/${_u}" tree)
      do
        _key=$(_config_get "vm/profile/${_runtime[profile]}/ssh-key/${_u}/${_hash}/key") || true
        if [[ -n $_key ]]
        then
         echo $(echo "$_key" | base64 -d)
        fi
      done | base64 -w 0)
      _config="${_config}!s:${_u}@${_key}"
    done
  fi
  echo "${_config}"
  return 0
}

_config_profile_rm() {
  if [[ -n $1 ]]
  then
    _config_rm "vm/profile/${1}/"
  else
    _abort_script "missing profile name for {G}-m -profile:<name>{N}"
  fi
}

_config_vm_user_add() {
local _uinfo="$1" _user="" _passowrd=""
  if [[ ${_uinfo} =~ @ ]]
  then
    _user="${_uinfo%@*}"
    _password="${_uinfo#*@}"
  else
    _user="${_uinfo}"
  fi
  if [[ ${_password} == "?" ]] || [[ -z ${_password} ]]
  then
    if command -v openssl &>/dev/null
    then
      _printf "Please enter (twice) the new password for user {G}${_user}\n"
      if _password=$(openssl passwd -6)
      then
        _password=$(echo -n "${_password}" | base64 -w 0)
      else
        _abort_script "aborted or not repeated correctly"
      fi
    else
      _abort_script "missinkg openssl tool ( to install: {G}sudo apt-get install -y openssl{N} )"
    fi
  fi
  _config_put "vm/profile/${_runtime[profile]}/user/${_user}" "${_password}"
}

# sudo@socha sudo@other
_config_vm_group_add() {
local _uinfo="$1" _user _group
  if [[ ${_uinfo} =~ @ ]]
  then
    _group="${_uinfo%@*}"
    _user="${_uinfo#*@}"
  else
    _abort_script "missing user for group"
  fi
  _config_put "vm/profile/${_runtime[profile]}/group/${_group}/${_user}"
}

# sudo@socha sudo@other
_config_vm_group_rm() {
local _uinfo="$1" _user _group
  if [[ ${_uinfo} =~ @ ]]
  then
    _group="${_uinfo%@*}"
    _user="${_uinfo#*@}"
  else
    _abort_script "missing user for group"
  fi
  _config_rm "vm/profile/${_runtime[profile]}/group/${_group}/${_user}"
  if [[ -z $(_config_find_all "vm/profile/${_runtime[profile]}/group/${_group}/" key) ]]
  then
    _config_rm "vm/profile/${_runtime[profile]}/group/${_group}"
  fi
}

_config_vm_user_rm() {
  _config_rm "vm/profile/${_runtime[profile]}/user/${1}"
}

_config_vm_generate_ssh_keys() {
local _opt="$1"
  if [[ ${_opt,,} == "off" ]]
  then
    _config_rm "vm/profile/${_runtime[profile]}/generate-ssh-keys"
  elif [[ ${_opt,,} == "on" ]]
  then
    _config_put "vm/profile/${_runtime[profile]}/generate-ssh-keys" "ON"
  else
    _abort_script "ON/OFF is only option supported for generate-ssh-keys"
  fi
}

# socha@~/.ssh/id_rsa.pub
_config_vm_ssh_key_add() {
local _ssh _size _hash _comment _type _rest _enc
local _uinfo="$1" _user _key _info

  if [[ ${_uinfo} =~ @ ]]
  then
    _user="${_uinfo%@*}"
    _key="${_uinfo#*@}"
  else
    _abort_script "missing key location for user"
  fi
  if _ssh=$(_realpath "${_key}")
  then
    if _info=$(ssh-keygen -l -E sha256 -f "${_ssh}")
    then
      read _size _hash _rest <<< "${_info}"
      # parese type and comment
      _rest=$(echo -n "${_rest}" | rev)
      read _type _comment <<< "${_rest}"
      _type=$(echo -n "$_type" | rev)
      _comment=$(echo -n "$_comment" | rev)
      _comment="${_comment%${_type}}"
      _type="${_type::-1}"
      _type="${_type:1}"
      if [[ $_hash =~ ^SHA256 ]]
      then
        # simple encoding
        _hash="${_hash/\//@}"
        _enc=$(base64 -w 0 "${_ssh}")
        _config_put "vm/profile/${_runtime[profile]}/ssh-key/${_user}/${_hash}/key" "${_enc}"
        _config_put "vm/profile/${_runtime[profile]}/ssh-key/${_user}/${_hash}/type" "${_type}"
        _config_put "vm/profile/${_runtime[profile]}/ssh-key/${_user}/${_hash}/comment" "${_comment}"
        _config_put "vm/profile/${_runtime[profile]}/ssh-key/${_user}/${_hash}/size" "${_size}"
        _config_put "vm/profile/${_runtime[profile]}/ssh-key/${_user}/${_hash}/from" "${_key}"
      else
        _abort_script "ssh key {G}%s{N} not usable" "${_key}"
      fi
    else
      _abort_script "unable to load ssh key {G}%s" "${_key}"
    fi
  else
    _abort_script "ssh key file {G}%s{N} not found" "${_key}"
 fi
}

_config_profile_set() {
local _val
  _config_ready
  _runtime[profile]="default"
  if _val=$(_config_get config/default-profile)
  then
    _runtime[profile]="${_val}"
  fi
}

_config_vm_profile_push() {
local _host="${1}" _addr _opts _profile="${_runtime[profile]}" _src
  if [[ -z ${_host} ]]
  then
    _abort_script "missing {G}host{N} name for {Y}push"
  fi
  command -v rsync &>/dev/null || _abort_script "{G}rsync{R} is required..."
  _src="${CONFIG}/vm/profile/${_profile}"
  if [[ ! -d ${_src} ]]
  then
    _abort_script "profile {G}%s{N} not found" "${_profile}"
  fi
  _host=$(_parse_host "${_host}")
  if [[ -z ${_host} ]]
  then
    _abort_script "{G}push{N} needs a remote host"
  fi
  if [[ ! -d ${CONFIG}/host/${_host} ]]
  then
    _abort_script "unknown host {G}%s" "${_host}"
  fi
  _addr=$(_config_get_host "${_host}")
  _opts=$(_ssh_options "${_host}")
  _verbose_printf "Pushing profile {G}%s{N} to {Y}%s\n" "${_profile}" "${_host}"
  if ! rsync -a --delete --mkpath --inplace \
        -e "ssh ${_opts}" \
        "${_src}/" "${_addr}:.config/rskvm/vm/profile/${_profile}/"
  then
    _abort_script "unable to push profile {G}%s{N} to {Y}%s" "${_profile}" "${_host}"
  fi
  _printf "profile {G}%s{N} pushed to {Y}%s\n" "${_profile}" "${_host}"
}

_config_vm() {
  _config_profile_set
  while [[ -n $1 ]]
  do
    case ${1,,} in
      list)
        _config_vm_profile_list
        shift
        ;;
      show)
        _config_vm_profile_show
        shift
        ;;
      get)
        _config_vm_profile_get
        shift
        ;;
      +profile:*|profile:*)
        if [[ -n "${1#*:}" ]]
        then
         _runtime[profile]="${1#*:}"
        else
          _abort_script "missing {G}profile{N} name"
        fi
        shift
        ;;
      -profile:*)
        _config_profile_rm "${1#*:}"
        shift
        ;;
      push:*)
        _config_vm_profile_push "${1#*:}"
        shift
        ;;
      active|default)
        _config_put "config/default-profile" "${_runtime[profile]}"
        shift
        ;;
      +user:*|user:*)
        _config_vm_user_add "${1#*:}"
        shift
        ;;
      -user:*)
        _config_vm_user_rm "${1#*:}"
        shift
        ;;
      +group:*|group:*)
        _config_vm_group_add "${1#*:}"
        shift
        ;;
      -group:*)
        _config_vm_group_rm "${1#*:}"
        shift
        ;;
      +ssh-key:*|ssh-key:*|+ssh:*|ssh:*)
        _config_vm_ssh_key_add "${1#*:}"
        shift
        ;;
      generate-ssh-keys:*)
        _config_vm_generate_ssh_keys "${1#*:}"
        shift
        ;;
      -ssh-key:*|-ssh:*)
        _config_vm_ssh_key_rm "${1#*:}"
        shift
        ;;
      --verbose|-v)
        VERBOSE=1
        shift
        ;;
      *)
        _abort_script "unknow config option {G}%s\n" "$1"
    esac
  done
}

_config_rskvm() {
  while [[ -n $1 ]]; do
    case ${1,,} in
      # For bash completion script
      ssh-vm-directory:*)
        _config_put "config/ssh-vm-directory" "${1#*:}"
        shift
        ;;
      default-image:*)
        if [[ -z ${1#*:} ]]
        then
          _abort_script "missing {G}default-image{N} name"
        fi
        _vm_set_default_image "${1#*:}"
        shift
        ;;
      *)
        _abort_script "unknow config option {G}%s\n" "$1"
    esac
  done
}

_mem_info() {
  free -h  --giga -t -w | head -n 2 | cut -c 15-
}

_mem_info_free() {
local _mem _used _free
  read _ _mem _used _free _ <<< $(free -h --giga | tail -n +2 | head -n 1)
  echo -n "${_mem}"
}

_storage_info() {
local _size _avail
  if [[ -n "${1}" ]] && [[ -d "${1}" ]]
  then
    read _size _avail <<< $(df --output=size,avail -h "${1}" | tail -n -1)
    echo -n "${_size}/${_avail}"
  fi
}

_cpu_model() {
local _cpu
  if ! _cpu=$(grep -m 1 "^model name" /proc/cpuinfo)
  then
    if ! _cpu=$(grep -m 1 "^Model" /proc/cpuinfo)
    then
      _cpu=": unknown"
    fi
  fi
  echo -n "${_cpu##*: }"
}

_cpu_all_cores() {
local _cores
  _cores=$(grep -c "^processor" /proc/cpuinfo)
  echo -n "${_cores}"
}

_cpu_phy_cores() {
local _cores
  if _cores=$(grep -m 1 "^cpu cores" /proc/cpuinfo)
  then
    _cores="${_cores##*: }"
  else
    _cores=$(grep -c "^processor" /proc/cpuinfo)
  fi
  echo -n "${_cores}"
}

_cpu_sockets() {
local _sockets
  _sockets=$(grep "^physical id" /proc/cpuinfo | sort -u | wc -l)
  [[ ${_sockets} -gt 0 ]] || _sockets=1
  echo -n "${_sockets}"
}

_config_host_remote_info() {
  _ssh "${_runtime[host]}" -c info
}

_config_host_info() {
local _socket _cpu _cores _all_cores
  _socket=$(_cpu_sockets)
  _cpu=$(_cpu_model)
  _cores=$(( ${_socket} * $(_cpu_phy_cores)))
  _all_cores=$(_cpu_all_cores)
  echo "CPU: ${_socket} x ${_cpu} ( ${_cores} / ${_all_cores} )"
  echo "STORAGE: $(_storage_info ${VM_STORAGE})"
  echo "MEMORY:"
  _mem_info
  echo "UPTIME:" $(uptime)
}

_config_host() {
local _val
  _config_ready
  while [[ -n $1 ]]
  do
    case ${1,,} in
      list|--list)
        _config_host_list
        shift
        ;;
      show)
        if _require_runtime host
        then
          if [[ ${_runtime[host]} == "me" ]]; then
            _config_me_show
          else
            _config_host_show
          fi
        else
          _abort_script "missing {G}host{N} name (required for {Y}show)"
        fi
        shift
        ;;
      ssh)
        shift
        if _require_runtime host
        then
            _ssh --pass -t "${_runtime[host]}" "$@"
            exit
        else
          _abort_script "missing {G}host{N} name (required for {Y}ssh)"
        fi
        ;;
      show:me)
        _config_me_show
        shift
        ;;
      show:*)
        if _require_runtime host
        then
          if _val=$(_extract_param "${1}")
          then
            _config_host_show_key "${_val}"
          else
            _abort_script "missing {G}key{N} for {Y}show:<key>"
          fi
        else
          _abort_script "missing {G}host{N} name (required for {Y}show:<key>)"
        fi
        shift
        ;;
      get:uri)
        if _require_runtime host
        then
          _print_line $(_vm_host_uri "${_runtime[host]}")
        else
          _abort_script "missing {G}host{N} name (required for {Y}show:<key>)"
        fi
        shift
        ;;
      +auth:*|auth:*)
        if _require_runtime host
        then
            _config_host_auth "${1#*:}"
        else
          _abort_script "missing {G}host{N} name (required for {Y}auth)"
        fi
        shift
        ;;
      +key:*|key:*|-key)
        if _require_runtime host
        then
          if [[ ${1} =~ : ]]
          then
            _config_host_key "${1#*:}"
          else
            _config_host_key
          fi
        else
          _abort_script "missing {G}host{N} name (required for key)"
        fi
        shift
        ;;
      +user:*|user:*|-user)
        if _require_runtime host
        then
          if [[ ${1} =~ : ]]
          then
            _config_host_user "${1#*:}"
          else
            _config_host_user
          fi
        else
          _abort_script "missing {G}host{N} name (required for user)"
        fi
        shift
        ;;
      info)
        if _require_runtime host
        then
          _config_host_remote_info
        else
          _config_host_info
        fi
        shift
        ;;
      +port:*|port:*|-port)
        if _require_runtime host
        then
          if [[ ${1} =~ : ]]
          then
            _config_host_port "${1#*:}"
          else
            _config_host_port
          fi
        else
          _abort_script "missing {G}host{N} name (required for port)"
        fi
        shift
        ;;
      +arch:*|arch:*|-arch)
        if _require_runtime host; then
          if [[ ${1} =~ : ]]; then
            _config_host_arch "${1#*:}"
          else
            _config_host_arch
          fi
        else
          _abort_script "missing {G}host{N} name (required for arch)"
        fi
        shift
        ;;
      plotka|+plotka)
        if _require_runtime host; then
          _config_host_plotka "${PLOTKA_DEFAULT}"
        else
          _abort_script "missing {G}host{N} name (required for plotka)"
        fi
        shift
        ;;
      plotka:*|+plotka:*)
        if _require_runtime host; then
          _config_host_plotka "${1#*:}"
        else
          _abort_script "missing {G}host{N} name (required for plotka)"
        fi
        shift
        ;;
      -plotka|-plotka:*)
        if _require_runtime host; then
          _config_host_plotka
        else
          _abort_script "missing {G}host{N} name (required for plotka)"
        fi
        shift
        ;;
      +host:me|host:me)
        # "me" addresses the local host config (global config/ namespace);
        # marker only, no /host/ entry is created.
        _runtime[host]="me"
        shift
        ;;
      +host:*)
        _config_host_add "${1#*:}"
        shift
        ;;
      host:*)
        _config_host_select "${1#*:}"
        shift
        ;;
      -host:*)
        _config_host_rm "${1#*:}"
        shift
        ;;
      +me:*|me:*|-me)
        if [[ ${1} =~ : ]]
        then
          _config_put "config/me" "${1#*:}"
        else
          _config_rm "config/me"
        fi
        shift
        ;;
      mode:*)
        case "${1#*:}" in
          host)
            _config_rm "config/mode"
            ;;
          client)
            _config_put "config/mode" "client"
            ;;
          *)
            _abort_script "unknown mode {G}%s{N} - use {G}host{N} or {G}client" "${1#*:}"
        esac
        shift
        ;;
      bridge:*)
        _config_put "config/bridge" "${1#*:}"
        shift
        ;;
      domain:*)
        local _dom="${1#*:}"
        _config_put "config/domain" "${_dom#.}"
        shift
        ;;
      address:*|+address:*|-address)
        if _require_runtime host
        then
          if [[ ${1} =~ : ]]
          then
            _config_host_address "${1#*:}"
          else
            _config_host_address
          fi
        else
          _abort_script "missing {G}host{N} name (required for address)"
        fi
        shift
        ;;
      --verbose|-v)
        VERBOSE=1
        shift
        ;;
      *)
        _abort_script "unknow config option {G}%s\n" "$1"
    esac
  done
}

_config_template_location() {
local _templates
  if _templates=$(_config_get "config/templates"); then
    echo -n "${_templates}"
  else
    echo -n "${HOME}/vm/template"
  fi
}

_config_storage_location() {
local _vm_storage mode
  if _vm_storage=$(_config_get "config/storage"); then
    echo -n "${_vm_storage}"
  else
    mode="$(stat -c "%a" ~)"
    [[ $(( mode & 1 )) -eq 1 ]] || chmod o+x "${HOME}" || true
    echo -n "${HOME}/vm/rskvm"
  fi
}

_config_default_bridge() {
local _bridge br
  if _bridge=$(_config_get "config/bridge"); then
    export BRIDGE="${_bridge}"
  else
    if ip -o link show dev host0 &>/dev/null; then
      export BRIDGE="host0"
    elif ip -o link show dev lan0 &>/dev/null; then
      export BRIDGE="lan0"
    elif ip -o link show dev vm0 &>/dev/null; then
      export BRIDGE="vm0"
    else
      _abort_script "Unable to locate default bridge device"
    fi
    _verbose_printf "Autoselecting default bridge: {G}${BRIDGE}\n"
    _config_put "config/bridge" "${BRIDGE}"
  fi
}

_ssh_options() {
local _tmp _key _user _port _opts
  _opts="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"
  if _tmp=$(_config_get "/host/${1}/auth")
  then
    if [[ $_tmp == "key" ]]
    then
      if _key=$(_config_get "/host/${1}/key")
      then
        _opts="${_opts} -i ${_key} -o IdentitiesOnly=yes"
      fi
    fi
  fi
  if _user=$(_config_get "/host/${1}/user")
  then
    _opts="${_opts} -l ${_user}"
  fi
  if ! _port=$(_config_get "/host/${1}/port")
  then
    _port="22"
  fi
  printf -- "%s -p %s" "${_opts}" "${_port}"
}

_ssh() {
local _addr _default _pass=0
  if [[ ${1} == "--pass" ]]
  then
    shift
    _pass=1
  fi
  _default="-T -o LogLevel=QUIET -o ConnectTimeout=20"
  while [[ ${1} =~ ^- ]]
  do
    _default="${_default} ${1}"
    shift
  done
  _default="${_default} $(_ssh_options "${1}")"
  _addr=$(_config_get_host "${1}")
  shift
  if [[ ${_pass} -eq 0 ]]
  then
    if [[ ${VERBOSE} -eq 1 ]]
    then
      echo "ssh ${_default} ${_addr} -- $ME $@" >>~/.rskvm.log
    fi
    ssh ${_default} ${_addr} -- $ME $@
  else
    if [[ ${VERBOSE} -eq 1 ]]
    then
      echo "ssh ${_default} ${_addr} -- $@" >>~/.rskvm.log
    fi
    ssh ${_default} ${_addr} -- $@
  fi
}

_pull_image() {
local _template=$1 _hash=$2 _url _format=""
  if ! _url=$(_config_get "image/alias/by-hash/${_hash}/url:${RSKVM_ARCH}")
  then
    _vm_update_images_quiet
  fi
  if _url=$(_config_get "image/alias/by-hash/${_hash}/url:${RSKVM_ARCH}")
  then
    _format="$(_config_get "image/alias/by-hash/${_hash}/format")" || true
    _format="${_format:-xz}"
    if curl --connect-timeout "${CURL_TIMEOUT}" -A "rskvm/1.0" -sIf -o /dev/null "${_url}"
    then
      _verbose_printf "Retrieving image template {G}%s{N} from {Y}%s\n" "${_template}" "${_url}"
      if [[ -f ${TEMPLATES}/${_template} ]]
      then
        _abort_script "obsolete image template present"
      fi
      if [[ ! -d ${TEMPLATES}/${_template} ]]
      then
        mkdir -p "${TEMPLATES}/${_template}"
      fi
      if [[ ! -d ${TEMPLATES}/${_template} ]]
      then
        _abort_script "unable to create image template directory at {Y}%s" "${TEMPLATES}/${_template}/"
      fi
      _printf "{R}{N}"
      if [[ ${_format} == "xz" ]]
      then
        if curl -A "rskvm/1.0" --connect-timeout "${CURL_TIMEOUT}" -#f "${_url}" | xzcat --uncompress --to-stdout --single-stream  | dd of="${TEMPLATES}/${_template}/${_hash}.download" status=none
        then
          mv "${TEMPLATES}/${_template}/${_hash}.download" "${TEMPLATES}/${_template}/${_hash}"
          _printf "{G}"
          _verbose_printf "Image {G}%s{N}/{G}%s{N} retrieved successfully!\n" "${_template}" "${_hash}"
        else
          _verbose_printf "{Y}WARNING: {N}unable to retrive image {G}%s {N}from {Y}url{N}\n" "${_template}" "${_url}"
        fi
      elif [[ ${_format} == "zst" ]]
      then
        if curl -A "rskvm/1.0" --connect-timeout "${CURL_TIMEOUT}" -#f "${_url}" | zstdmt -qdfc | dd of="${TEMPLATES}/${_template}/${_hash}.download" status=none
        then
          mv "${TEMPLATES}/${_template}/${_hash}.download" "${TEMPLATES}/${_template}/${_hash}"
          _printf "{G}"
          _verbose_printf "Image {G}%s{N}/{G}%s{N} retrieved successfully!\n" "${_template}" "${_hash}"
        else
          _verbose_printf "{Y}WARNING: {N}unable to retrive image {G}%s {N}from {Y}url{N}\n" "${_template}" "${_url}"
        fi
      else
        _abort_script "usupported image format: {R}%s" "${_format}"
      fi
    else
      _verbose_printf "{Y}WARNING: {N}unable to locate image {G}%s {N}at {Y}url{N}\n" "${_template}" "${_url}"
    fi
  else
    _verbose_printf "{Y}WARNING: {N}no {G}url{N} for image {Y}%s{N} definied!\n" "${_template}"
  fi
}

_vm_pull_image() {
local _template="${1}" _hash="${2}" _template_file
  _check_local_access
  if [[ -z ${TEMPLATES} ]]
  then
    _abort_script "missing {G}TEMPLATES{N} env!"
  fi
  if [[ -z ${_hash} ]]
  then
    if ! _hash=$(_config_get "image/master/${_template}/hash:${RSKVM_ARCH}")
    then
      _abort_script "unable to locate {G}hash{R} for template {Y}%s{N} (%s)" "${_template}" "${RSKVM_ARCH}"
    fi
  fi
  _template_file="${TEMPLATES}/${_template}/${_hash}"
  if [[ -f ${_template_file} ]]
  then
    _verbose_printf "Image template {G}%s{N}/{G}%s{N} already present\n" "${_template}" "${_hash}"
    return 0
  fi
  if [[ ! -d ${TEMPLATES} ]]
  then
    _verbose_printf "Creating virtual machine template directory at {G}%s\n" "${TEMPLATES}"
    mkdir -p "${TEMPLATES}"
  fi
  if [[ ! -d ${TEMPLATES} ]]
  then
    _abort_script "unable to create {G}template{N} directory at {Y}%s" "${TEMPLATES}"
  fi
  _verbose_printf "Looking for image template {G}%s{N}/{G}%s{N} at {Y}%s\n" "${_template}" "${_hash}" "${KVMREPO}"
  _pull_image "${_template}" "${_hash}"
  if [[ ! -f ${_template_file} ]]
  then
    _abort_script "unable to retrieve image template {G}%s{N}/{G}%s{N}" "${_template}" "${_hash}"
  fi
}

vm_config() {
local _config _name=$1
  if [[ -n "${_X_SOCHA_PROFILE}" ]]
  then
    _config="${_X_SOCHA_PROFILE}"
  else
    _config=$(_config_vm_profile_get)
  fi
  if [[ -z ${_name} ]]
  then
    _abort_script "empty vm name given"
  fi
  _config="${_config}!h:$(_fqdn "${_name}")!m:dns:300"
  echo "${_config}"
}

vm_create() {
local _name="${1}" _template="${2}" _ram=${3} _cpu=${4} _opts="${5}" _hash="${6}"
local _os _variant _info _storage_bus _user
local _template_file _template_image _template_format
local _params _firmware _firmware_verbose _graphics
  _check_local_access
  if [[ -z ${VM_STORAGE} ]]
  then
    _abort_script "missing {G}VM_STORAGE{N} env!"
  fi
  if [[ -z ${BRIDGE} ]]
  then
    _abort_script "missing {G}BRIDGE{N} env!"
  fi
  if [[ -z ${TEMPLATES} ]]
  then
    _abort_script "missing {G}TEMPLATES{N} env!"
  fi
  if [[ ! -d ${TEMPLATES} ]]
  then
    _verbose_printf "Creating virtual machine template directory at {G}%s\n" "${TEMPLATES}"
    mkdir -p "${TEMPLATES}"
  fi
  if [[ ! -d ${TEMPLATES} ]]
  then
    _abort_script "unable to create {G}template{N} directory at {Y}%s" "${TEMPLATES}"
  fi
  if [[ ! -d ${VM_STORAGE} ]]
  then
    _verbose_printf "Creating virtual machine storage directory at {G}%s\n" "${VM_STORAGE}"
    mkdir -p "${VM_STORAGE}"
  fi
  if [[ ! -d ${VM_STORAGE} ]]
  then
    _abort_script "unable to create {G}vm storage{N} directory at {Y}%s" "${VM_STORAGE}"
  fi
  if LANG=C virsh dominfo "${_name}" &>/dev/null
  then
    _abort_script "virtual machine with {G}%s{N} name already exist!" "${_name}"
  fi
  if [[ -f ${VM_STORAGE}/${_name}.vm ]]
  then
    _abort_script "disk image for {G}%s {N}already exists!" "${_name}"
  fi
  if [[ -z ${_hash} ]]
  then
    if ! _hash=$(_config_get "image/master/${_template}/hash:${RSKVM_ARCH}")
    then
      _abort_script "unable to locate {G}hash{R} for template {Y}%s{N} (%s)" "${_template}" "${RSKVM_ARCH}"
    fi
  fi
  _template_file="${TEMPLATES}/${_template}/${_hash}"
  if [[ ! -f ${_template_file} ]]
  then
    _verbose_printf "Looking for image template {G}%s{N}/{G}%s{N} at {Y}%s\n" "${_template}" "${_hash}" "${KVMREPO}"
    _pull_image "${_template}" "${_hash}"
  fi
  if [[ ! -f ${_template_file} ]]
  then
    _abort_script "unable to locate template image {G}%s{N}/{G}%s{N} at {Y}%s" "${_template}" "${_hash}" "${TEMPLATES}"
  fi
  if ! _os=$(_config_get "image/master/${_template}/os"); then
    _os="linux"
  fi
  if ! _user=$(_config_get "image/master/${_template}/user:root"); then
    _user=""
  fi
  if ! _variant=$(_config_get "image/master/${_template}/variant"); then
    _variant="generic"
  fi
  if ! _storage_bus=$(_config_get "image/master/${_template}/storage_bus"); then
    _storage_bus="virtio"
  fi
  if ! _info=$(_config_get "image/master/${_template}/info"); then
    _info="UNKNOW"
  fi
  if _firmware=$(_config_get "image/master/${_template}/firmware:${RSKVM_ARCH}")
  then

    if [[ ${_opts} =~ :bios: ]] && [[ ! ${_firmware} =~ :bios: ]]
    then
      _abort_script "bios firmware requested but not supported by image"
    fi
    if [[ ${_opts} =~ :uefi: ]] && [[ ! ${_firmware} =~ :uefi: ]]
    then
      _abort_script "uefi firmware requested but not supported by image"
    fi

    if [[ ${_opts} =~ :uefi: ]]
    then
      _opts="${_opts//preferuefi:/}"
      _opts="${_opts//bios:/}"
      _opts="${_opts//uefi:/}"
      _opts+="uefi:"
    elif [[ ${_opts} =~ :bios: ]]
    then
      _opts="${_opts//preferuefi:/}"
      _opts="${_opts//bios:/}"
      _opts="${_opts//uefi:/}"
      _opts+="bios:"
    elif [[ ${_opts} =~ :preferuefi: ]] && [[ ${_firmware} =~ :uefi: ]]
    then
      _opts="${_opts//preferuefi:/}"
      _opts="${_opts//bios:/}"
      _opts="${_opts//uefi:/}"
      _opts+="uefi:"
    elif [[ ${_firmware} =~ :@bios: ]]
    then
      _opts+="bios:"
    elif [[ ${_firmware} =~ :@uefi: ]]
    then
      _opts+="uefi:"
    fi
  else
    if [[ ${_opts} =~ :uefi: ]]
    then
      _abort_script "uefi firmware not supported by image"
    fi
  fi
  _firmware_verbose="$(_firmware_describe "${_firmware}" "@" "")"
  if [[ ${_opts} =~ :uefi: ]]
  then
    _firmware_verbose+="= UEFI"
  else
    _firmware_verbose+="= BIOS"
  fi
  _verbose_printf "{G}%s{N}@{G}%s{N}\n  TEMPLATE: {Y}%s{N}\n  TYPE:     {Y}%s{N}\n  VARIANT:  {Y}%s{N}\n  FIRMWARE: {Y}%s{N}\n  RAM:      {Y}%s{N}\n  CPU:      {Y}%s{N}\n" "${_name}" "$(_who_am_i)" "${_template}" "${_os}" "${_variant}" "${_firmware_verbose}" "${_ram}" "${_cpu}"

  _params=()
  _params+=( --name "${_name}" )
  _params+=( --os-variant "${_variant}" )
  _params+=( --memory "${_ram}" )
  _params+=( --vcpus sockets=1,threads=1,cores=${_cpu} )
  _params+=( --disk "path=${VM_STORAGE}/${_name}.vm,bus=${_storage_bus},cache=writeback" )
  _params+=( --network "bridge=$BRIDGE,model=virtio" )
  _params+=( --metadata title="$_name / ${_info}" )
  if ! _graphics=$(_config_get "image/master/${_template}/graphics:${RSKVM_ARCH}"); then
    _graphics="spice,image.compression=auto_glz"
  fi
  if [[ ${_graphics} != "none" ]]; then
    _params+=( --graphics "${_graphics}" )
  fi
  _params+=( --channel unix,target_type=virtio,name=org.qemu.guest_agent.0 )
  if [[ ! ${_opts} =~ :novsock: ]]
  then
    _params+=( --vsock cid.auto=yes )
  fi

  if [[ ! ${_opts} =~ :noconfig: ]]
  then
    if ! _config=$(vm_config "${_name}")
    then
      _abort_script "unable to prepare virtual machine cloud config!"
    fi
    _params+=( --sysinfo "oemStrings.entry0=${_config}" )
  fi

  if [[ ${_opts} =~ :full: ]]
  then
    _params+=( --metadata description="$ME / ${_template} / full-clone" )
    _verbose_printf "Cloning image {G}%s{N} to {Y}%s\n" "${_template}/${_hash}" "${_name}.vm"
    qemu-img convert -q -f qcow2 -O qcow2 "${_template_file}" "${VM_STORAGE}/${_name}.vm"
  else
    _params+=( --metadata description="$ME / ${_template} / link-clone" )
    _verbose_printf "Linking image {G}%s{N} to {Y}%s\n" "${_template}/${_hash}" "${_name}.vm"
    qemu-img create -q -f qcow2 -F qcow2 -b "${_template_file}" "${VM_STORAGE}/${_name}.vm"
  fi
  if [[ ${_opts} =~ :nested: ]]
  then
    _params+=( --cpu mode=host-passthrough,disable=hypervisor )
  else
    _params+=( --cpu mode=host-passthrough )
  fi
  if [[ ${_opts} =~ :uefi: ]]
  then
    _params+=( --boot uefi )
  fi
  if [[ ${_opts} =~ :noboot: ]]
  then
    _params+=( --noreboot )
  fi
  _params+=( --hvm --virt-type kvm --noautoconsole --import --quiet )
  if [[ ${EXPLAIN} -eq 1 ]]; then
    echo virt-install "${_params[@]}"
  fi
  declare -G __time_create
  __time_create="$(date +%s%3N 2>/dev/null)" || true
  virt-install "${_params[@]}"
  _save_ssh_host "${_name}" "${_os}" "${_user}"
  _verbose_printf "{G}%s {Y}created successfully!\n" "${_name}"
}

_extract_param() {
local _param="${1}"
  while [[ ${_param} =~ : ]]
  do
    _param="${_param#*:}"
  done
  if [[ -n ${_param} ]]
  then
    echo -n "${_param}"
    return 0
  fi
  return 1
}

_save_ssh_host() {
  local vmd
  local ssh_host="${1-}"
  local os="${2-}"
  local user="${3-}"
  local vmhost="${RSKVM_HOST}"
  [[ ${IS_REMOTE-0} -eq 0 ]] || return 0
  if [[ -z ${user} ]]; then
    if [[ ${os} == "windows" ]]; then
      user="administrator"
    else
      user="root"
    fi
  fi
  [[ ${vmhost} != "localhost" ]] || vmhost="$(_who_am_i)" || true
  if vmd=$(_config_get "config/ssh-vm-directory"); then
    if [[ -n ${vmd} ]]; then
      [[ -n ${ssh_host} ]] || return 0
      [[ -e ${HOME}/.ssh/${vmd} ]] || mkdir -p "${HOME}/.ssh/${vmd}"
      if [[ ${os} == "windows" ]]; then
        {
          printf -- "Host %s %s\n" "$(_fqdn "${ssh_host}")" "${ssh_host}"
          printf -- "  Hostname %s\n" "$(_fqdn "${ssh_host}")"
          printf -- "  User %s\n" "${user}"
          printf -- "  StrictHostKeyChecking no\n"
          printf -- "  UserKnownHostsFile /dev/null\n"
          printf -- "  LogLevel ERROR\n"
        } >"${HOME}/.ssh/${vmd}/${ssh_host}@${vmhost}"
      else
        {
          printf -- "Host %s %s\n" "$(_fqdn "${ssh_host}")" "${ssh_host}"
          printf -- "  Hostname %s\n" "$(_fqdn "${ssh_host}")"
          printf -- "  User %s\n" "${user}"
        } >"${HOME}/.ssh/${vmd}/${ssh_host}@${vmhost}"
      fi
    fi
  fi
}

_remove_ssh_host() {
  local vmd
  local vmhost="${RSKVM_HOST}"
  [[ ${IS_REMOTE-0} -eq 0 ]] || return 0
  [[ ${vmhost} != "localhost" ]] || vmhost="$(_who_am_i)" || true
  if vmd=$(_config_get "config/ssh-vm-directory"); then
    if [[ -n ${vmd} ]]; then
      local ssh_host="${1:-}"
      [[ -n ${ssh_host} ]] || return 0
      if [[ -f ${HOME}/.ssh/${vmd}/${ssh_host}@${vmhost} ]]; then
        rm -- "${HOME}/.ssh/${vmd}/${ssh_host}@${vmhost}"
      fi
      if [[ -f ${HOME}/.ssh/${vmd}/${ssh_host} ]]; then
        rm -- "${HOME}/.ssh/${vmd}/${ssh_host}"
      fi
    fi
  fi
}

_parse_host() {
local _name="${1}" _host _local
  if [[ -z "${_name}" ]]
  then
    return
  fi
  if [[ ${_name} =~ @ ]]
  then
    _host="${_name##*@}"
  else
    _host="${_name}"
  fi
  if [[ ${_host} =~ : ]]
  then
    _host="${_host%%:*}"
  fi
  if _local=$(_config_get "config/me")
  then
    if [[ ${_local} != ${_host} ]]
    then
      echo "${_host}"
    fi
  else
    if [[ ${_host} != $(_who_am_i) ]] && [[ ${_host} != $(hostname) ]]
    then
      echo "${_host}"
    fi
  fi
}

_vm_get_ip4_addr() {
local _name="${1}" _info _mac _bridge _ip
  if ! _bridge=$(_config_get "config/bridge")
  then
    _config_default_bridge
    _bridge=$BRIDGE
  fi
  if _mac=$(LANG=C virsh domiflist "${_name}" 2>/dev/null | fgrep "${_bridge}" | egrep -i -o '([a-f0-9][a-f0-9]:){5}[a-f0-9][a-f0-9]')
  then
    if _info=$(LANG=C virsh domifaddr --domain "${_name}" --full --source=agent 2>/dev/null | fgrep -i "${_mac}" | fgrep -i ipv4 | egrep -o "[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+")
    then
      for _ip in ${_info}
      do
        if [[ -n ${_ip} ]] && [[ ! ${_ip} =~ ^169\.254 ]]
        then
          echo -n "${_ip}"
          break
        fi
      done
    fi
  fi
}

_check_local_access() {
local _val
  if _val=$(_config_get "config/mode") && [[ ${_val} == "client" ]]
  then
    _abort_script "this machine runs in {G}client{N} mode - no local VM operations!"
  fi
}

_list_all_vm() {
local _host _quiet="${1}" _me _val
  _me="$(_who_am_i)"
  if ! _val=$(_config_get "config/mode") || [[ ${_val} != "client" ]]
  then
    if ! _list_vm ${_quiet} "@${_me}"
    then
      :
    fi
  fi
  for _host in $(_config_find_all host tree)
  do
    if [[ ${_host} == ${_me} ]]
    then
      continue
    fi
    if ! _list_vm ${_quiet} "@${_host}"
    then
      :
    fi
  done
}

_list_vm() {
local _uuid _list _desc _state _title _os _color _protected _name _me _quiet="${1}" _host _ip _val _q
  shift
  if [[ "${1}" == "@" ]] && [[ ${IS_REMOTE} -eq 0 ]]
  then
    _list_all_vm "${_quiet}"
    return 0
  fi
  if [[ ${IS_REMOTE} -eq 0 ]]
  then
    _host=$(_parse_host "${1}")
    if [[ -n ${_host} ]]
    then
      if [[ ${_quiet} == "1" ]]
      then
        _q="--lq"
      else
        _q="--list"
      fi
      if ! _ssh "${_host}" --remote ${_q}
      then
        if [[ ${_quiet} -eq 0 ]]
        then
          _printf "{Y}WARNING{N}: connection to {G}%s{N} failed!\n" "${_host}"
        fi
        #_abort_script "connection to {G}%s{N} failed!" "${_host}"
      fi
      return
    else
      _check_local_access
    fi
  fi
  _me=$(_who_am_i)
  _list=$(virsh list --all --uuid)
  for _uuid in ${_list}
  do
    _desc=$(LANG=C virsh desc "${_uuid}")
    if [[ ! ${_desc} =~ rskvm ]]
    then
      continue
    fi
    if _is_vm_hidden "${_uuid}"
    then
      continue
    fi
    _protected=0
    if _is_vm_protected "${_uuid}"
    then
      _protected=1
    fi
    _name=$(LANG=C virsh domname "${_uuid}")
    _name="${_name}@${_me}"
    if [[ ${_quiet} == "1" ]]
    then
      printf "%s\n" "${_name}"
    else
      _state=$(LANG=C virsh domstate "${_uuid}")
      _title=$(LANG=C virsh desc --title "${_uuid}")
      if [[ ${_title} =~ / ]]
      then
        _os="${_title#*/ }"
        _title="${_title% /*}"
      else
        _os=""
      fi
      _ip="-"
      case "${_state,,}" in
        running)
          _color="{G}"
          _ip=$(_vm_get_ip4_addr "${_uuid}")
          if [[ -z ${_ip} ]]
          then
            _ip="retrieving"
          fi
          ;;
        "in shutdown")
          _color="{C}"
          _state="stopping"
          ;;
        "shut off")
          _color="{R}"
          _state="stopped"
          ;;
        *)
          _color="{N}"
      esac
      if [[ ${_protected} -eq 1 ]]
      then
        _printf "${_color}%-9s{N}" "${_state}"
        _printf "{R}+{Y}%-40s{C}%-16s{N}%s\n" "${_name}" "${_ip}"  "${_os}"
      else
        _printf "${_color}%-10s{N}" "${_state}"
        _printf "{Y}%-40s{C}%-16s{N}%s\n" "${_name}" "${_ip}" "${_os}"
      fi
    fi
  done
}

_check_catalog_present() {
local _var _name
  for _name in $@; do
    _var="_${_name}"
    if [[ -z ${!_var+x} ]]; then
      if [[ -z ${_image+x} ]]; then
        _abort_script "missing catalog definition for parameter {G}${_name}"
      else
        _abort_script "missing catalog definition for parameter {G}${_name}{N} for image {Y}${_image}"
      fi
    fi
  done
}

_vm_update_images_quiet() {
local _verbose
  _verbose="${VERBOSE}"
  VERBOSE=0
  _vm_update_images
  VERBOSE="${_verbose}"
}

# build image list
_vm_update_images() {
local _catalog _entry _image _format _os _variant _images _aliases _alias _info _default _storage_bus _hash _arch _graphics _wait _ram _cpu
  # images are already refresehd in this session
  if [[ ${_IMAGE_REFRESHED} -eq 1 ]]
  then
    return 0
  fi
  _config_rm "/image"
  _config_put "/image/version" "1"
  declare -A _images
  if curl -A "rskvm/1.0" --connect-timeout "${CURL_TIMEOUT}" -sIf -o /dev/null "${KVMREPO}/catalog"
  then
    if _catalog=$(curl -A "rskvm/1.0" --connect-timeout "${CURL_TIMEOUT}" -sf "${KVMREPO}/catalog")
    then
      _image=""
      set -- ${_catalog}
      while [[ -n "${1}" ]]
      do
        case "${1}" in
          image:*)
            # Default storage bus
            _storage_bus="virtio"
            _image="${1#*:}"
            _check_catalog_present image
            unset _format _os _variant _aliases _info _hash _firmware
            _images[${_image}]="${_image}"
            _config_put "image/master/${_image}/image" "${_image}"
            ;;
          info:*)
            _info="${1#*:}"
            _check_catalog_present image info
            _info="${_info//+/ }"
            _config_put "image/master/${_image}/info" "${_info}"
            ;;
          format:*)
            _format="${1#*:}"
            _check_catalog_present image format
            _config_put "image/master/${_image}/format" "${_format}"
            ;;
          os:*)
            _os="${1#*:}"
            _check_catalog_present image os
            _config_put "image/master/${_image}/os" "${_os}"
            ;;
          variant:*)
            _variant="${1#*:}"
            _check_catalog_present image variant
            _config_put "image/master/${_image}/variant" "${_variant}"
            ;;
          firmware:*:*)
            local _firmwares _fw _firmware
            _firmwares="${1#*:}"
            _arch="${_firmwares%:*}"
            _firmwares="${_firmwares#*:}"
            _check_catalog_present image
            _firmware=""
            for _fw in ${_firmwares//,/ }
            do
              [[ -n ${_fw} ]] || continue
              case "${_fw,,}" in
                bios)
                  _firmware+=":bios"
                  ;;
                bios+)
                  _firmware+=":@bios:bios"
                  ;;
                uefi+)
                  _firmware+=":@uefi:uefi"
                  ;;
                uefi)
                  _firmware+=":uefi"
                  ;;
              esac
            done
            [[ -z ${_firmware} ]] || _firmware+=":"
            _config_put "image/master/${_image}/firmware:${_arch}" "${_firmware}"
            ;;
          storage-bus:*)
            _storage_bus="${1#*:}"
            _check_catalog_present image
            _config_put "image/master/${_image}/storage_bus" "${_storage_bus}"
            ;;
          graphics:*:*)
            _graphics="${1#*:}"
            _arch="${_graphics%:*}"
            _graphics="${_graphics#*:}"
            _check_catalog_present image
            _config_put "image/master/${_image}/graphics:${_arch}" "${_graphics}"
            ;;
          hash:*:*)
            _hash="${1#*:}"
            _arch="${_hash%:*}"
            _hash="${_hash#*:}"
            _check_catalog_present image
            _verbose_printf "image {G}%s{N} / {M}%s{N} updated (%s)\n" "${_image}" "${_hash}" "${_arch}"
            _config_put "image/master/${_image}/hash:${_arch}" "${_hash}"
            _config_put "image/master/${_image}/url:${_arch}" "${KVMREPO}/image/${_image}/${_hash}"
            _config_link "image/master/${_image}" "image/alias/by-hash/${_hash}"
            ;;
          user:*:*)
            local _role _user
            _user="${1#*:}"
            _role="${_user%:*}"
            _user="${_user#*:}"
            _check_catalog_present image
            _config_put "image/master/${_image}/user:${_role}" "${_user}"
            ;;
          ram:*)
            _ram="${1#*:}"
            if [[ ${_ram} =~ ^[0-9]+$ ]]
            then
              _check_catalog_present image
              _config_put "image/master/${_image}/ram" "${_ram}"
            else
              _abort_script "unable to parse {G}ram{R} option for image {Y}${_image}"
            fi
            ;;
          cpu:*)
            _cpu="${1#*:}"
            if [[ ${_cpu} =~ ^[0-9]+$ ]]
            then
              _check_catalog_present image
              _config_put "image/master/${_image}/cpu" "${_cpu}"
            else
              _abort_script "unable to parse {G}cpu{R} option for image {Y}${_image}"
            fi
            ;;
          wait:*)
            _wait="${1#*:}"
            if [[ ${_wait} =~ ^[0-9]+:([0-9]*[.])?[0-9]+:[0-9]+$ ]]
            then
              _check_catalog_present image
              _config_put "image/master/${_image}/wait_params" "${_wait}"
            else
              _abort_script "unable to parse {G}wait{R} option for image {Y}${_image}"
            fi
            ;;
          alias:*)
            _aliases="${1#*:}"
            _check_catalog_present image variant aliases os variant format info storage_bus hash
            for _alias in ${_aliases//,/ }
            do
              if [[ -z ${_alias} ]]
              then
                continue
              fi
              if [[ -n ${_images[${_alias}]} ]]
              then
                _abort_script "image alias {G}${_alias} {N}is already defined for image {Y}${_images[${_alias}]}"
              fi
              _images[${_alias}]="${_image}"
              _config_link "image/master/${_image}" "image/alias/by-image/${_image}/${_alias}"
              _config_link "image/master/${_image}" "image/alias/by-name/${_alias}"
              _verbose_printf "  alias {Y}%s{N}\n" "${_alias}"
            done
            ;;
          *)
            _abort_script "{Y}ERROR: {N}unknow catalog option {G}${1}\n"
        esac
        shift
      done
      if _default=$(_config_get config/default-image)
      then
        if [[ -z ${_images[${_default}]} ]]
        then
          _verbose_printf "removing missing default image {G}${_default}\n"
          _config_rm config/default-image
        fi
      fi
      if ! _default=$(_config_get config/default-image)
      then
        # set new default image
        for _image in ${PREFERED_TEMPLATE[@]}
        do
          if [[ -n ${_images[${_image}]} ]]
          then
            _verbose_printf "Auto selecting default image {G}${_image}{N}.\n"
            _config_put "config/default-image" "${_image}"
            break
          fi
        done
      fi
      if ! _default=$(_config_get config/default-image)
      then
        _printf "{Y}WARNING: {N}no defualt template set!\n"
      fi
      _IMAGE_REFRESHED=1
    else
      _abort_script "unable to retrive image catalog"
    fi
  fi
}

_vm_list_images() {
local _image _same _aliases _alias _list _default _def_ind
  _default=$(_config_get config/default-image) || true
  _list=$(_config_find_all image/master tree | sort)
  for _image in ${_list}
  do
    _config_get "image/master/${_image}/hash:${RSKVM_ARCH}" check || continue
    if [[ ${_default} == ${_image} ]]
    then
      _printf " {R}${_image} {C}(%s / %s)\n" "$(_config_get image/master/${_image}/os)" "$(_config_get image/master/${_image}/info)"
    else
      _printf " {G}${_image} {C}(%s / %s)\n" "$(_config_get image/master/${_image}/os)" "$(_config_get image/master/${_image}/info)"
    fi
    _aliases=$(_config_find_all "image/alias/by-image/${_image}" tree | sort)
    if [[ -n ${_aliases} ]]
    then
      _printf "   "
      for _alias in ${_aliases}
      do
        _printf "{Y}${_alias} "
      done
      _printf "\n"
    fi
  done
}

_firmware_describe() {
local _firmware="$1" _pre="$2" _post="$3" _out=""
  if [[ -z ${_firmware} ]] || [[ ${_firmware} =~ :@bios: ]]
  then
    _out+="${_pre}BIOS${_post} "
  elif [[ ${_firmware} =~ :bios: ]]
  then
    _out+="BIOS "
  fi
  if [[ ${_firmware} =~ :@uefi: ]]
  then
    _out+="${_pre}UEFI${_post} "
  elif [[ ${_firmware} =~ :uefi: ]]
  then
    _out+="UEFI "
  fi
  echo -n "${_out}"
}

_vm_show_image() {
local _spec="${1:-}" _image _host="" _arch _val _key _w=12
  _image="${_spec%%@*}"
  if [[ ${_spec} == *@* ]]
  then
    _host="${_spec#*@}"
  fi
  if [[ -z ${_image} ]]
  then
    if ! _image=$(_config_get "config/default-image")
    then
      _vm_update_images_quiet
    fi
    if ! _image=$(_config_get "config/default-image")
    then
      _abort_script "no image selected and no default image set!"
    fi
  fi
  if ! _config_get "image/master/${_image}/image" check && ! _config_get "image/alias/by-name/${_image}/image" check
  then
    _vm_update_images_quiet
  fi
  if ! _val=$(_config_get "image/master/${_image}/image") && ! _val=$(_config_get "image/alias/by-name/${_image}/image")
  then
    _abort_script "unknown image {G}%s" "${_image}"
  fi
  _image="${_val}"
  _arch="${RSKVM_ARCH}"
  if [[ -n ${_host} ]] && [[ ${_host} != $(_who_am_i) ]]
  then
    if [[ ! -d ${CONFIG}/host/${_host} ]]
    then
      _abort_script "unknown host {G}%s" "${_host}"
    fi
    _arch=$(_config_get "host/${_host}/arch") || _arch="${RSKVM_ARCH}"
  fi
  if ! _config_get "image/master/${_image}/hash:${_arch}" check
  then
    _abort_script "no {G}%s{N} image for template {Y}%s" "${_arch}" "${_image}"
  fi
  _printf "{Y}%${_w}s {G}%s\n" "IMAGE:" "${_image}"
  _val=$(_config_find_all "image/alias/by-image/${_image}" tree | sort)
  if [[ -n ${_val} ]]
  then
    _printf "{Y}%${_w}s {G}%s\n" "ALIASES:" "${_val//$'\n'/ }"
  fi
  for _key in info os variant format
  do
    if _val=$(_config_get "image/master/${_image}/${_key}")
    then
      _printf "{Y}%${_w}s {G}%s\n" "${_key^^}:" "${_val}"
    fi
  done
  _printf "{Y}%${_w}s {G}%s\n" "ARCH:" "${_arch}"
  for _key in hash url
  do
    if _val=$(_config_get "image/master/${_image}/${_key}:${_arch}")
    then
      _printf "{Y}%${_w}s {G}%s\n" "${_key^^}:" "${_val}"
    fi
  done
  _val=$(_config_get "image/master/${_image}/firmware:${_arch}") || _val=""
  _val="$(_firmware_describe "${_val}" "" "+")"
  _printf "{Y}%${_w}s {G}%s\n" "FIRMWARE:" "${_val% }"
  if _val=$(_config_get "image/master/${_image}/graphics:${_arch}")
  then
    _printf "{Y}%${_w}s {G}%s\n" "GRAPHICS:" "${_val}"
  fi
  if _val=$(_config_get "image/master/${_image}/storage_bus")
  then
    _printf "{Y}%${_w}s {G}%s\n" "STORAGE-BUS:" "${_val}"
  fi
  for _key in $(_config_find_all "image/master/${_image}" key | sort)
  do
    [[ ${_key} == user:* ]] || continue
    _val=$(_config_get "image/master/${_image}/${_key}") || continue
    _printf "{Y}%${_w}s {G}%s\n" "USER:" "${_key#user:}:${_val}"
  done
  for _key in ram cpu
  do
    if _val=$(_config_get "image/master/${_image}/${_key}")
    then
      _printf "{Y}%${_w}s {G}%s\n" "${_key^^}:" "${_val}"
    fi
  done
  if _val=$(_config_get "image/master/${_image}/wait_params")
  then
    _printf "{Y}%${_w}s {G}%s\n" "WAIT:" "${_val}"
  fi
}

_vm_set_default_image() {
local _image=$1 _val _tmp
  if ! _val=$(_config_get "image/master/${_image}/image")
  then
    _vm_update_images_quiet
  fi
  if _val=$(_config_get "image/master/${_image}/image")
  then
    _verbose_printf "Setting up {G}${_val}{N} as the default image.\n"
    _config_put "config/default-image" "${_val}"
  else
    _abort_script "unable to set {G}${_image}{N} as default image!\n"
  fi
}

# [?+-^]name[/template][@host][:ram][:cpu] [host:name] [template:name] [ram:N] [cpu:N] [name:vm-name] [do:delete|create|query]
_vm_parse_spec() {
local _cmd _tmp
local _do _host _ram _cpu _template _name
local _rest=()
local me="$(_who_am_i)"

  _do="$1"
  shift
  if [[ -n "${1}" ]]
  then
    _cmd="${1}"
    if [[ ${_cmd::1} == "-" ]]
    then
      _cmd="${_cmd:1}"
      if [[ -z ${_do} ]] || [[ ${_do} == "delete" ]]
      then
        _do="delete"
      else
        _abort_script "other action selected: {Y}%s" "${_do}"
      fi
    elif [[ ${_cmd::1} == "+" ]]
    then
      _cmd="${_cmd:1}"
      if [[ -z ${_do} ]] || [[ ${_do} == "create-wait" ]] || [[ ${_do} == "create" ]]
      then
        _do="create-wait"
      elif [[ ${_do} != "pull" ]]
      then
        _abort_script "other action selected: {Y}%s" "${_do}"
      fi
    elif [[ ${_cmd::1} == "^" ]]
    then
      _cmd="${_cmd:1}"
      if [[ -z ${_do} ]] || [[ ${_do} == "exists" ]]
      then
        _do="exists"
      else
        _abort_script "other action selected: {Y}%s" "${_do}"
      fi
    elif [[ ${_cmd::1} == "?" ]]
    then
      _cmd="${_cmd:1}"
      if [[ -z ${_do} ]] || [[ ${_do} == "query" ]]
      then
        _do="query"
      else
        _abort_script "other action selected: {Y}%s" "${_do}"
      fi
    else
      if [[ -z ${_do} ]]
      then
        _do="create"
      fi
    fi
    if [[ ${_cmd} =~ @ ]]; then
      _name="${_cmd%%@*}"
      _host="${_cmd##*@}"
      _host="${_host%%:*}"
      _cmd="${_cmd##*@}"
    else
      _host="localhost"
      _name="${_cmd%%:*}"
    fi
    if [[ ${_host} == ${me} ]]; then
      _host="localhost"
    fi
    if [[ ${_cmd} =~ : ]]; then
      _tmp="${_cmd%%:*}"
      _cmd="${_cmd#${_tmp}}"
    else
      _cmd=""
    fi
    if [[ ${_name} =~ / ]]; then
      _template="${_name##*/}"
      _name="${_name%%/*}"
    fi

    # ram/cpu
    if [[ ${_cmd} =~ ^: ]]
    then
      _ram="${_cmd#*:}"
      _cmd="${_ram}"
      _ram="${_ram%%:*}"
      _cmd="${_cmd#${_ram}}"
      if [[ ${_cmd} =~ ^: ]]
      then
        _cpu="${_cmd##*:}"
      fi
    fi
  fi
  # Verify
  if [[ -z ${_ram} ]]
  then
    _ram=0
  fi
  if [[ -z ${_cpu} ]]
  then
    _cpu=0
  fi
  if [[ ! ${_do} =~ ^(delete|create|create-wait|query|start|stop|console|viewer|guard|protect|unguard|unprotect|hide|unhide|exists|commit|pull)$ ]]
  then
    _abort_script "unknow {G}action{N}: {Y}${_do}"
  fi
  if [[ ${#_name} -lt 2 ]]
  then
    _abort_script "name {G}%s{N} too short!" "${_name}"
  fi
  if [[ ${#_name} -gt 63 ]]
  then
    _abort_script "name {G}%s{N} too long!" "${_name}"
  fi
  _name="${_name,,}"
  if ! _verify_name "${_name}"
  then
    _abort_script "incorrect name: {Y}%s {N}allowed characters: {Y}[a-z][a-z0-9.-]*[a-z0-9]" "${_name}"
  fi
  if ! _verify_hostname "${_host}"
  then
    _abort_script "incorrect hostname: {Y}%s" "${_host}"
  fi
  if [[ ! ${_ram} =~ ^[0-9]+$ ]]
  then
    _abort_script "invalid RAM size specified: {Y}%s" "${_ram}"
  fi
  if [[ ! ${_cpu} =~ ^[0-9]+$ ]]
  then
    _abort_script "invalid CPU count specified: {Y}%s" "${_cpu}"
  fi
  if [[ -n "${_template}" ]]
  then
    if ! _val=$(_config_get "image/master/${_template}/image")
    then
      if ! _val=$(_config_get "image/alias/by-name/${_template}/image")
      then
        _vm_update_images_quiet
      fi
    fi
    if _val=$(_config_get "image/master/${_template}/image")
    then
      _template="${_val}"
    else
      if _val=$(_config_get "image/alias/by-name/${_template}/image")
      then
        _template="${_val}"
      else
        _abort_script "unknown template {G}%s{N} selected!" "$_template"
      fi
    fi
  else
    if ! _template=$(_config_get "config/default-image")
    then
      _vm_update_images_quiet
    fi
    if ! _template=$(_config_get "config/default-image")
    then
      _abort_script "no tempalate selected and no default template set!"
    fi
    if _val=$(_config_get "image/master/${_template}/image")
    then
      _template="${_val}"
    else
      if _val=$(_config_get "image/alias/by-name/${_template}/image")
      then
        _template="${_val}"
      else
        _abort_script "unknown template {G}%s{N} selected!" "$_template"
      fi
    fi
  fi

  if [[ $_ram -eq 0 ]]
  then
    if ! _ram=$(_config_get "/image/master/${_template}/ram")
    then
      _ram="${DEFAULT_RAM}"
    fi
  fi
  if [[ $_ram -le 128 ]]
  then
    _ram="$((${_ram} << 10))"
  fi

  if [[ $_cpu -eq 0 ]]
  then
    if ! _cpu=$(_config_get "/image/master/${_template}/cpu")
    then
      _cpu="${DEFAULT_CPU}"
    fi
  fi
  if [[ $_cpu -gt 32 ]] && [[ $FORCE -eq 0 ]]
  then
    _abort_script "CPU count greater than {G}32{N} - use {Y}--force{N} to confirm!"
  fi
  if [[ $_ram -gt 65536 ]] && [[ $FORCE -eq 0 ]]
  then
    _abort_script "RAM size greater than {G}64GB{N} - use {Y}--force{N} to confirm!"
  fi

  if [[ ${_name} == ${me} ]]; then
    _abort_script "same name as host selected!"
  fi
  if [[ -d ${CONFIG}/host/${_name} ]]; then
    _abort_script "same name as existing host selected!"
  fi

  export RSKVM_DO="${_do}"
  export RSKVM_NAME="${_name}"
  export RSKVM_TEMPLATE="${_template}"
  export RSKVM_RAM="${_ram}"
  export RSKVM_CPU="${_cpu}"
  export RSKVM_HOST="${_host}"
}

_who_am_i() {
local me
  if ! me="$(_config_get "/config/me")"; then
    me="$(hostname)"
  fi
  printf -- "%s" "${me}"
}

_vm_wait_for_me() {
local _name="${1}" _host="${2}" _template="${3}" _wait_params _ip _done=0 _cnt=0 _wait_count _wait_sleep _wait_progress
local os
  _wait_params=$(_config_get "/image/master/${_template}/wait_params") || true
  os=$(_config_get "/image/master/${_template}/os") || true
  if [[ ${_wait_params} =~ ^[0-9]+:([0-9]*[.])?[0-9]+:[0-9]+$ ]]
  then
    IFS=":" read _wait_count _wait_sleep _wait_progress  <<< "${_wait_params}"
  else
    _wait_count=180
    _wait_sleep=0.25
    _wait_progress=4
  fi
  _printf "{G}%s{N}@{Y}%s{N} " "${_name}" "${_host}"
  while [[ ${_done} -eq 0 ]]
  do
    _ip=$(_vm_get_ip4_addr "${_name}")
    if [[ -n ${_ip} ]]
    then
      _done=1
    else
      if [[ ${_cnt} -gt ${_wait_count} ]]
      then
        _done=1
      else
        if [[ $((${_cnt} % ${_wait_progress})) -eq 0 ]]
        then
          _printf "{R}."
        fi
        sleep "${_wait_sleep}"
      fi
    fi
    ((_cnt++)) || true
  done
  if [[ -n ${_ip} ]]
  then
    local __time_stop __time_total __time_ready __time_output
    __time_stop="$(date +%s%3N 2>/dev/null)" || true
    _plotka "+[${_ip}].$(_fqdn "${_name}")"
    sleep 0.4
    __time_total="$(( __time_stop - __time_start))"
    __time_ready="$(( __time_stop - __time_create))"
    if [[ $(( __time_total - __time_ready )) -lt 1000 ]]; then
      printf -v __time_output "(%s.%s s)" "$(( __time_total / 1000 ))" "$(( __time_total % 1000 ))"
    else
      printf -v __time_output "(%s.%s / %s.%s s)" "$(( __time_total / 1000 ))" "$(( __time_total % 1000 ))" "$(( __time_ready / 1000 ))" "$(( __time_ready % 1000 ))"
    fi
    _printf " {Y}%s {M}%s\n" "${_ip}" "${__time_output}"
  else
    _printf " {Y}TIMEOUT\n"
  fi
}

_is_vm_hidden() {
local _name="${1}" result=""
  if result=$(virsh metadata --config --domain "${_name}" --uri "${NSURI}hide" 2>/dev/null); then
    if [[ ${#result} -gt 0 ]]; then
      return 0
    fi
  fi
  return 1
}

_is_vm_protected() {
local _name="${1}" result=""
  if result=$(virsh metadata --config --domain "${_name}" --uri "${NSURI}protect" 2>/dev/null); then
    if [[ ${#result} -gt 0 ]]; then
      return 0
    fi
  fi
  return 1
}

_is_vm_exists() {
local _name="${1}" _desc
  if [[ -n "${_name}" ]]
  then
    if _desc=$(LANG=C virsh desc "${_name}" 2>/dev/null)
    then
      if [[ ${_desc} =~ rskvm ]]
      then
        return 0
      fi
    fi
  fi
  return 1
}

_vm_commit_backing() {
local _vm="${1}" _disk _other
  if _is_vm_exists "${_vm}"
  then
    _vm_start "${_vm}"
    virsh domblklist "${_vm}" | tail -2 | egrep . | while read _disk _other
    do
      _printf "Comitting {G}%s{N} on {Y}%s\n" "${_disk}" "${_vm}"
      virsh blockpull --domain "${_vm}" "${_disk}" --wait --verbose
    done
  else
    _abort_script "no such vm {G}%s" "${_vm}"
  fi
}

_vm_protect() {
local _name="${1}" _desc
  if [[ -n "${_name}" ]]
  then
    if ! _desc=$(LANG=C virsh desc "${_name}" 2>/dev/null)
    then
      _abort_script "virtual machine {G}%s{N} not found" "${_name}"
    fi
    if [[ ! ${_desc} =~ rskvm ]]
    then
      _abort_script "virtual machine not supported by $ME"
    fi
    _verbose_printf "Setting protected state on {G}%s{N}.\n" "${_name}"
    if ! LANG=C virsh metadata --config --domain "${_name}" --uri "${NSURI}protect" --key 'rskvm-protect' --set '<enable/>' &>/dev/null
    then
      _abort_script "Unable to set protected state on {G}%s{N}..." "${_name}"
    fi
  fi
}

_vm_unprotect() {
local _name="${1}" _desc
  if [[ -n "${_name}" ]]
  then
    if ! _desc=$(LANG=C virsh desc "${_name}" 2>/dev/null)
    then
      _abort_script "virtual machine {G}%s{N} not found" "${_name}"
    fi
    if [[ ! ${_desc} =~ rskvm ]]
    then
      _abort_script "virtual machine not supported by $ME"
    fi
    _verbose_printf "Setting unprotected state on {G}%s{N}.\n" "${_name}"
    if ! LANG=C virsh metadata --config --domain "${_name}" --uri "${NSURI}protect" --remove &>/dev/null
    then
      _abort_script "Unable to set unprotected state on {G}%s{N}..." "${_name}"
    fi
  fi
}

_vm_hide() {
local _name="${1}" _desc
  if [[ -n "${_name}" ]]
  then
    if ! _desc=$(LANG=C virsh desc "${_name}" 2>/dev/null)
    then
      _abort_script "virtual machine {G}%s{N} not found" "${_name}"
    fi
    if [[ ! ${_desc} =~ rskvm ]]
    then
      _abort_script "virtual machine not supported by $ME"
    fi
    _verbose_printf "Setting hidden state on {G}%s{N}.\n" "${_name}"
    if ! LANG=C virsh metadata --config --domain "${_name}" --uri "${NSURI}hide" --key 'rskvm-hide' --set '<enable/>' &>/dev/null
    then
      _abort_script "Unable to set hidden state on {G}%s{N}..." "${_name}"
    fi
  fi
}

_vm_unhide() {
local _name="${1}" _desc
  if [[ -n "${_name}" ]]
  then
    if ! _desc=$(LANG=C virsh desc "${_name}" 2>/dev/null)
    then
      _abort_script "virtual machine {G}%s{N} not found" "${_name}"
    fi
    if [[ ! ${_desc} =~ rskvm ]]
    then
      _abort_script "virtual machine not supported by $ME"
    fi
    _verbose_printf "Setting unhidden state on {G}%s{N}.\n" "${_name}"
    if ! LANG=C virsh metadata --config --domain "${_name}" --uri "${NSURI}hide" --remove &>/dev/null
    then
      _abort_script "Unable to set unhidden state on {G}%s{N}..." "${_name}"
    fi
  fi
}

_vm_delete() {
local _name="${1}" _desc
  if [[ -n "${_name}" ]]; then
    if ! _desc=$(LANG=C virsh desc "${_name}" 2>/dev/null); then
      _abort_script "virtual machine {G}%s{N} not found" "${_name}"
    fi
    if [[ ! ${_desc} =~ rskvm ]]; then
      _abort_script "virtual machine not supported by $ME"
    fi
    if _is_vm_protected "${_name}"; then
      _abort_script "virtual machine {G}%s{N} is protected" "${_name}"
    fi
    #_verbose_printf "Shutting down VM {G}%s\n" "${_name}"
    #if virsh shutdown "${_name}" --mode agent &>>~/.rskvm.log; then
    #  sleep 1
    #fi
    #if virsh shutdown "${_name}" &>>~/.rskvm.log; then
    #  sleep 1
    #fi
    _verbose_printf "Removing VM {G}%s\n" "${_name}"
    _remove_ssh_host "${_name}" || true
    _plotka "-$(_fqdn "${_name}")" || true
    virsh destroy --domain "${_name}" &>>~/.rskvm.log || true
    # Bug in Ubuntu 22.04?
    # error: unsupported flags (0x2) in function virStorageBackendVolDeleteLocal
    # removed: --delete-storage-volume-snapshots
    virsh undefine --domain "${_name}" --remove-all-storage --managed-save --snapshots-metadata --checkpoints-metadata --nvram &>>~/.rskvm.log || true
    if [[ -f ${VM_STORAGE}/${_name}.vm ]]; then
      _printf "orphan image: {R}%s.vm\n" "${_name}"
      rm -f "${VM_STORAGE}/${_name}.vm" || true
    fi
  fi
}

# Register/deregister a name with the plotka DNS registry.
# _op is the bare op token (without the leading ':'), e.g. "+[10.0.0.5].web.vm" or "-web.vm".
# Prefers the dedicated plotka-register binary, falls back to dig, warns (verbose) if neither exists.
# Compose a fully-qualified VM name: <name> plus the configured DOMAIN. The dot
# separator is inserted only when DOMAIN is non-empty (empty -> bare name).
_fqdn() {
  printf '%s' "${1-}${DOMAIN:+.${DOMAIN}}"
}

# A disabled host has PLOTKA_SERVER empty -> no-op.
_plotka() {
local _op="${1-}"
  [[ -n ${PLOTKA_SERVER} ]] || return 0
  if command -v plotka-register &>/dev/null; then
    plotka-register "@${PLOTKA_SERVER}" "${_op}" >/dev/null 2>&1 || true
  elif command -v dig &>/dev/null; then
    dig "@${PLOTKA_SERVER}" +short ":${_op}" >/dev/null 2>&1 || true
  else
    _verbose_printf "{Y}WARNING: {N}no {G}plotka-register{N}/{G}dig{N} available - skipping plotka {Y}%s\n" "${_op}"
  fi
}

_vm_host_uri() {
local _host="${1}" _uri _addr _user _port
  _uri="qemu+ssh://"
  if _user=$(_config_get "/host/${_host}/user")
  then
    _uri="${_uri}${_user}@"
  fi
  _addr=$(_config_get_host "${_host}")
  _uri="${_uri}${_addr}"
  if _port=$(_config_get "/host/${_host}/port")
  then
    _uri="${_uri}:${_port}"
  fi
  _uri="${_uri}/system"
  echo -n "${_uri}"
}

_vm_run_console() {
local _name="${1}" _host="${2}" _uri _addr
  if _addr=$(_config_get_host "${_host}")
  then
    _uri="qemu:///system"
    _ssh --pass -t -enone "${_host}" virsh --connect="${_uri}" console --force --domain "${_name}"
  fi
}

_vm_run_viewer() {
local _name="${1}" _host="${2}" _uri _addr
  if [[ -n ${DISPLAY} ]]
  then
    if _addr=$(_config_get_host "${_host}")
    then
      # some hacks to be quiet
      ssh-keygen -R "${_addr}" &>/dev/null || true
      ssh-keyscan -H "${_addr}" 2>/dev/null >>~/.ssh/known_hosts || true
      _uri=$(_vm_host_uri "${_host}")
      (virt-viewer --connect="${_uri}" "${_name}"&)
    fi
  else
    _abort_script "missing env {R}DISPLAY\n"
  fi
}

_vm_start() {
local _vm="${1}"
  virsh start --domain "${_vm}" &>>~/.rskvm.log || true
}

# Process global options
_vm_manager() {
local _args=() _val

  if [[ -z $1 ]]
  then
    _usage
    exit 1
  fi

  _config_profile_set

  VERBOSE=0
  FORCE=0
  LIST=0
  LIST_Q=0
  LIST_IMAGES=0
  UPDATE_IMAGES=0

  while [[ -n "${1}" ]]
  do
    _cmd="$1"
    case "${_cmd,,}" in
      --help|-h)
        _usage
        exit 1
        ;;
      --usage)
        _reference
        exit 1
        ;;
      --list|-l)
        LIST=1
        ;;
      -l@)
        LIST=1
        _args+=("@")
        ;;
      --lq)
        LIST=1
        LIST_Q=1
        ;;
      --lq@)
        LIST=1
        LIST_Q=1
        _args+=("@")
        ;;
      --verbose|-v)
        VERBOSE=1
        ;;
      --explain)
        EXPLAIN=1
        ;;
      plotka:*)
        PLOTKA_SERVER="${_cmd#*:}"
        ;;
      domain:*)
        DOMAIN="${_cmd#*:}"
        ;;
      --remote)
        IS_REMOTE=1
        # quick fix for ssh ptty
        #stty -onlcr
        ;;
      --image-list)
        LIST_IMAGES=1
        ;;
      --image-update)
        UPDATE_IMAGES=1
        ;;
      *)
        _args+=("${1}")
    esac
    shift
  done

  set -- "${_args[@]}"

  if [[ ${UPDATE_IMAGES} -eq 1 ]]
  then
    _vm_update_images
    exit
  fi
  if [[ ${LIST_IMAGES} -eq 1 ]]
  then
    _vm_list_images
    exit
  fi
  if [[ ${LIST} -eq 1 ]]
  then
     _list_vm "${LIST_Q}" "$@"
    exit
  fi
  _vm_manager_process "$@"
}

_vm_manager_process() {
local _rest=() _val _remote _action _hash _remote_hash _os _user

  if [[ -z $1 ]]; then
    exit
  fi

  FORCE=0
  VM_CONSOLE=0
  VM_VIEWER=0
  VM_URI=0
  RSKVM_OPTS=":"

  _action=""
  _hash=""
  while [[ -n "${1}" ]]; do
    _cmd="$1"
    case "${_cmd,,}" in
       cloud-config:*)
        if _val=$(_extract_param "${1}")
        then
          if _val=$(echo "${_val}" | base64 -d 2>/dev/null)
          then
            if [[ ${_val} =~ ^dmi-spark:: ]]
            then
              export _X_SOCHA_PROFILE="${_val}"
            else
              _abort_script "unknow data format for profile configuration"
            fi
          else
            _abort_script "garbage data as configuration profile passed"
          fi
        else
          _abort_script "{G}cloud-config{N} missing configuration"
        fi
        ;;
      profile:*)
        if _val=$(_extract_param "${1}")
        then
          _runtime[profile]="${_val}"
        else
          _abort_script "missing {G}profile{N} name"
        fi
        ;;
      hash:*)
        if _val=$(_extract_param "${1}")
        then
          _hash="${_val}"
        fi
        ;;
      --force)
        FORCE=1
        ;;
      --full)
        RSKVM_OPTS+="full:"
        ;;
      --link)
        RSKVM_OPTS="${RSKVM_OPTS//full:/}"
        ;;
      --nested)
        RSKVM_OPTS+="nested:"
        ;;
      --update)
        _verbose_printf "Update templates (local) ...\n"
        _vm_update_images_quiet
        RSKVM_OPTS+=":remoteupdate:"
        ;;
      --remote-update)
        if [[ ${IS_REMOTE} -eq 1 ]]
        then
          _verbose_printf "Update templates (remote) ...\n"
          _vm_update_images_quiet
        else
          RSKVM_OPTS+=":remoteupdate:"
        fi
        ;;
      --prefer-uefi)
        RSKVM_OPTS="${RSKVM_OPTS//preferuefi:/}"
        RSKVM_OPTS="${RSKVM_OPTS//uefi:/}"
        RSKVM_OPTS="${RSKVM_OPTS//bios:/}"
        RSKVM_OPTS+="preferuefi:"
        ;;
      --uefi)
        RSKVM_OPTS="${RSKVM_OPTS//preferuefi:/}"
        RSKVM_OPTS="${RSKVM_OPTS//uefi:/}"
        RSKVM_OPTS="${RSKVM_OPTS//bios:/}"
        RSKVM_OPTS+="uefi:"
        ;;
      --bios)
        RSKVM_OPTS="${RSKVM_OPTS//preferuefi:/}"
        RSKVM_OPTS="${RSKVM_OPTS//uefi:/}"
        RSKVM_OPTS="${RSKVM_OPTS//bios:/}"
        RSKVM_OPTS+="bios:"
        ;;
      --no-config)
        RSKVM_OPTS+="noconfig:"
        ;;
      --vsock)
        case "${2,,}" in
          auto)
            RSKVM_OPTS="${RSKVM_OPTS//novsock:/}"
            ;;
          off)
            RSKVM_OPTS="${RSKVM_OPTS//novsock:/}"
            RSKVM_OPTS+="novsock:"
            ;;
          *)
            _abort_script "{G}--vsock{N} takes {Y}auto{N} or {Y}off"
            ;;
        esac
        shift
        ;;
      --stop)
        _action="stop"
        ;;
      --start)
        _action="start"
        ;;
      --wait)
        _action="create-wait"
        ;;
      --create)
        _action="create"
        ;;
      --query)
        _action="query"
        ;;
      --no-boot)
        RSKVM_OPTS="${RSKVM_OPTS//noboot:/}"
        RSKVM_OPTS+="noboot:"
        ;;
      --boot)
        RSKVM_OPTS="${RSKVM_OPTS//noboot:/}"
        ;;
      --pull)
        _action="pull"
        ;;
      --delete)
        _action="delete"
        ;;
      --console)
        _action="console"
        ;;
      --view)
        _action="viewer"
        ;;
      --protect)
        _action="protect"
        ;;
      --unprotect)
        _action="unprotect"
        ;;
      --hide)
        _action="hide"
        ;;
      --unhide)
        _action="unhide"
        ;;
      --exists)
        _action="exists"
        ;;
      --commit)
        _action="commit"
         ;;
      *)
        _rest+=("${@}")
        break
    esac
    shift
  done
  set -- "${_rest[@]}"

  if [[ -z "${1}" ]]; then
    return 0
  fi
  _vm_parse_spec "${_action}" "$@"
  if [[ ${IS_REMOTE} -eq 0 ]] && _domain=$(_config_get "config/domain"); then
    DOMAIN="${_domain}"
  fi
  # Local execution bypasses the remote forwarder; the local host plotka registry
  # lives in the global config/ namespace (host:me). Default off when unset.
  if [[ ${IS_REMOTE} -eq 0 && ${RSKVM_HOST} == "localhost" ]]; then
    if _local_plotka=$(_config_get "config/plotka") && [[ -n ${_local_plotka} ]]; then
      PLOTKA_SERVER="${_local_plotka}"
    fi
  fi
  if [[ ${RSKVM_DO} == "console" ]]; then
      _vm_run_console "${RSKVM_NAME}" "${RSKVM_HOST}"
  elif [[ ${RSKVM_DO} == "viewer" ]]; then
      _vm_run_viewer "${RSKVM_NAME}" "${RSKVM_HOST}"
  elif [[ ${RSKVM_HOST} == "localhost" ]]; then
    _check_local_access
    if [[ ${RSKVM_DO} != "pull" ]]; then
      _config_default_bridge
    fi
    case "${RSKVM_DO}" in
      start)
        _vm_start "${RSKVM_NAME}"
        ;;
      stop)
        if ! virsh shutdown --mode agent --domain "${RSKVM_NAME}" &>>~/.rskvm.log
        then
          virsh shutdown --domain "${RSKVM_NAME}" &>>~/.rskvm.log || true
        fi
        ;;
      create-wait|create)
        declare -G __time_start
        __time_start="$(date +%s%3N 2>/dev/null)" || true
        vm_create ${RSKVM_NAME} ${RSKVM_TEMPLATE} ${RSKVM_RAM} ${RSKVM_CPU} "${RSKVM_OPTS}" "${_hash}"
        if [[ ${RSKVM_DO} == "create-wait" ]] && ! [[ ${RSKVM_OPTS} =~ :noboot: ]]; then
          _vm_wait_for_me "${RSKVM_NAME}" "$(_who_am_i)" "${RSKVM_TEMPLATE}"
        fi
        ;;
      pull)
        _vm_pull_image "${RSKVM_TEMPLATE}" "${_hash}"
        ;;
      query)
        _val=$(_vm_get_ip4_addr "${RSKVM_NAME}")
        if [[ -n ${_val} ]]
        then
          printf "%s\n" "${_val}"
        fi
        ;;
      exists)
        if _is_vm_exists "${RSKVM_NAME}"
        then
          exit 0
        fi
        exit 1
        ;;
      delete)
        _vm_delete "${RSKVM_NAME}"
        ;;
      commit)
        _vm_commit_backing "${RSKVM_NAME}"
        ;;
      protect|guard)
        _vm_protect "${RSKVM_NAME}"
        exit 0
        ;;
      unprotect|unguard)
        _vm_unprotect "${RSKVM_NAME}"
        exit 0
        ;;
      hide)
        _vm_hide "${RSKVM_NAME}"
        exit 0
        ;;
      unhide)
        _vm_unhide "${RSKVM_NAME}"
        exit 0
        ;;
      console)
        ;;
      viewer)
        ;;
      *)
        _abort_script "unsupported action: {G}%s" "${RSKVM_DO}"
    esac
  else
    _remote="--remote"
    if [[ ${VERBOSE} -eq 1 ]]
    then
      _remote="${_remote} --verbose"
    fi
    if [[ ${EXPLAIN} -eq 1 ]]; then
      _remote="${_remote} --explain"
    fi
    case "${RSKVM_DO}" in
      create|create-wait)
        _val=$(_config_vm_profile_get)
        if [[ -n ${_val} ]]; then
          _val=$(echo -n "${_val}" | base64 -w 0)
          _remote="${_remote} cloud-config:${_val}"
        fi
      ;;
    esac
    if [[ ${RSKVM_OPTS} =~ :full: ]]; then
      _remote="${_remote} --full"
    fi
    if [[ ${RSKVM_OPTS} =~ :noconfig: ]]; then
      _remote="${_remote} --no-config"
    fi
    if [[ ${RSKVM_OPTS} =~ :novsock: ]]; then
      _remote="${_remote} --vsock off"
    fi
    if [[ ${RSKVM_OPTS} =~ :nested: ]]; then
      _remote="${_remote} --nested"
    fi
    if [[ ${RSKVM_OPTS} =~ :uefi: ]]; then
      _remote="${_remote} --uefi"
    fi
    if [[ ${RSKVM_OPTS} =~ :remoteupdate: ]]; then
      _remote="${_remote} --remote-update"
    fi
    if [[ ${RSKVM_OPTS} =~ :preferuefi: ]]; then
      _remote="${_remote} --prefer-uefi"
    fi
    if [[ ${RSKVM_OPTS} =~ :noboot: ]]; then
      _remote="${_remote} --no-boot"
    fi
    local _remote_arch
    _remote_arch=$(_config_get "host/${RSKVM_HOST}/arch") || _remote_arch="${RSKVM_ARCH}"
    if _remote_hash=$(_config_get "image/master/${RSKVM_TEMPLATE}/hash:${_remote_arch}"); then
      _remote="${_remote} hash:${_remote_hash}"
    else
      _abort_script "no {G}%s{N} image for template {Y}%s" "${_remote_arch}" "${RSKVM_TEMPLATE}"
    fi
    if _remote_plotka=$(_config_get "host/${RSKVM_HOST}/plotka") && [[ -n ${_remote_plotka} ]]; then
      _remote="${_remote} plotka:${_remote_plotka}"
    fi
    _remote="${_remote} domain:${DOMAIN}"
    if [[ ${RSKVM_DO} == "exists" ]]
    then
      local _rc=0
      _ssh "${RSKVM_HOST}" ${_remote}  --exists ${RSKVM_NAME}/${RSKVM_TEMPLATE}:${RSKVM_RAM}:${RSKVM_CPU} || _rc=$?
      exit ${_rc}
    fi
    local _do_opt="--${RSKVM_DO}"
    case "${RSKVM_DO}" in
      create-wait)
        _do_opt="--wait"
        ;;
      viewer)
        _do_opt="--view"
        ;;
      guard)
        _do_opt="--protect"
        ;;
      unguard)
        _do_opt="--unprotect"
        ;;
    esac
    if ! _ssh "${RSKVM_HOST}" ${_remote}  ${_do_opt} ${RSKVM_NAME}/${RSKVM_TEMPLATE}:${RSKVM_RAM}:${RSKVM_CPU}; then
      _abort_script "remote ssh invocation failed!"
    fi
    if ! _os=$(_config_get "image/master/${RSKVM_TEMPLATE}/os"); then
      _os="linux"
    fi
    if ! _user=$(_config_get "image/master/${RSKVM_TEMPLATE}/user:root"); then
      _user=""
    fi
    case "${RSKVM_DO}" in
      create|create-wait)
        _save_ssh_host "${RSKVM_NAME}" "${_os}" "${_user}"
        ;;
      delete)
        _remove_ssh_host "${RSKVM_NAME}"
        ;;
    esac
  fi
  shift
  if [[ -n ${1} ]]; then
    _vm_manager_process "$@"
  fi
}

_check_host_is_fresh() {
  if command -v virsh &>/dev/null
  then
    return 1
  fi
  if command -v virt-install &>/dev/null
  then
    return 1
  fi
  if command -v qemu-img &>/dev/null
  then
    return 1
  fi
  return 0
}

_is_correct_subnet() {
local _subnet="$1" _net_addr _net _netmask _ip_string _cidr_string
  _ip_string=$(_ip_from_cidr "${_subnet}")
  _cidr_string=$(_cidr_from_cidr "${_subnet}")
  if [[ ${_cidr_string} -gt 24 ]]
  then
    return 1
  fi
  if [[ ${_cidr_string} -lt 16 ]]
  then
    return 1
  fi
  _net=$(_ip2long "${_ip_string}")
  _netmask=$(_cidr2long "${_cidr_string}")
  _net_addr=$(( _net & _netmask ))
  if [[ ${_net_addr} -eq ${_net} ]]
  then
    return 0
  fi
  return 1
}

_netmask_from_subnet() {
local _subnet="$1" _netmask _cidr_string
  _cidr_string=$(_cidr_from_cidr "${_subnet}")
  _netmask=$(_cidr2long "${_cidr_string}")
  echo -n $(_long2ip "${_netmask}")
}

_first_ip_from_subnet() {
local _subnet="$1" _net_addr _ip_string
  _ip_string=$(_ip_from_cidr "${_subnet}")
  _net_addr=$(_ip2long "${_ip_string}")
  echo -n $(_long2ip $((++_net_addr)))
}

_start_ip_from_subnet() {
local _subnet="$1" _net_addr _ip_string  _prefix
  _ip_string=$(_ip_from_cidr "${_subnet}")
  _prefix=$(_cidr_from_cidr "${_subnet}")
  _net_addr=$(_ip2long "${_ip_string}")
  if [[ ${_prefix} -ge 24 ]]
  then
    _net_addr=$(( _net_addr + 64 ))
  else
    _net_addr=$(( _net_addr + 256 ))
  fi
  echo -n $(_long2ip ${_net_addr})
}

_end_ip_from_subnet() {
local _subnet="$1" _net_addr _net _netmask _ip_string _cidr_string
  _ip_string=$(_ip_from_cidr "${_subnet}")
  _cidr_string=$(_cidr_from_cidr "${_subnet}")
  _net=$(_ip2long "${_ip_string}")
  _netmask=$(_cidr2long "${_cidr_string}")
  _netmask=$(( ~_netmask ))
  _net_addr=$(( (_net | _netmask) - 1 ))
  echo -n $(_long2ip ${_net_addr})
}

_is_netmask_subnet_valid() {
local _subnet="$1" _netmask="$2" _net _cidr
  if _is_ip "${_netmask}"
  then
    _cidr=$(_cidr_from_cidr "${_subnet}")
    _net=$(_cidr2long "${_cidr}")
    _netmask=$(_ip2long "${_netmask}")
    if [[ ${_net} -eq ${_netmask} ]]
    then
      return 0
    fi
  fi
  return 1
}

_is_ip_subnet_valid() {
local _subnet="$1" _first_ip="$2" _start_ip="$3" _end_ip="$4" _net _cidr _netmask _ip _last_ip
  for _ip in "${_first_ip}" "${_start_ip}" "${_end_ip}"
  do
    if ! _is_ip "${_ip}"
    then
      return 1
    fi
  done
  _net=$(_ip_from_cidr "${_subnet}")
  _net=$(_ip2long "${_net}")
  _cidr=$(_cidr_from_cidr "${_subnet}")
  _netmask=$(_cidr2long "${_cidr}")
  _first_ip=$(_ip2long "${_first_ip}")
  _start_ip=$(_ip2long "${_start_ip}")
  _end_ip=$(_ip2long "${_end_ip}")
  _last_ip=$(( _net | (~_netmask & 0xffffffff)))
  if [[ $(( _net & _netmask )) -eq $(( _first_ip & _netmask )) ]]
  then
    if [[ $(( _net & _netmask )) -eq $(( _start_ip & _netmask )) ]]
    then
      if [[ $(( _net & _netmask )) -eq $(( _end_ip & _netmask )) ]]
      then
        if [[ ${_start_ip} -gt ${_first_ip} ]]
        then
          if [[ ${_start_ip} -lt ${_end_ip} ]]
          then
            if [[ ${_end_ip} -lt ${_last_ip} ]] && [[ $(( _end_ip - _start_ip )) -ge 128  ]]
            then
              return 0
            fi
          fi
        fi
      fi
    fi
  fi
  return 1
}

_setup_host() {
  _printf "\n{G}READY\n\n"
  _printf "run:\n\n"
  _printf "  {Y}$ME -c me:<name>\n"
  _printf "  {Y}$ME -m user:${_user}@? user:root@? ssh:root@~/.ssh/authorized_keys ssh:${_user}@~/.ssh/authorized_keys group:sudo@${_user}\n"
}

_setup_remote_host_test() {
local _host="${1}" _out
  shift
  if _out=$(_ssh --pass -t "${_host}" $@)
  then
    echo -n "${_out}"
    return 0
  fi
  return 1
}

_is_ip() {
  if [[ ${1} =~ ^(([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])\.){3}([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])$ ]]
  then
    return 0
  fi
  return 1
}

_ip_from_cidr() {
  if _is_cidr ${1}
  then
    echo "${1%%/*}"
  fi
}

_cidr_from_cidr() {
  if _is_cidr $1
  then
    echo "${1##*/}"
  fi
}

_ip2long() {
local ip="${1}" o1 o2 o3 o4
  if _is_ip "${1}"
  then
    IFS="." read o1 o2 o3 o4 <<< "$ip"
    echo -n $(( ($o1 << 24) + ($o2 << 16) + ($o3 << 8) + $o4))
  fi
}

_long2ip() {
local _long="$1"
  if [[ ${_long} =~ ^-?[0-9]+$ ]]
  then
    _long=$(( _long & 0xffffffff ))
    echo -n "$(((${_long} >> 24)&255)).$(((${_long} >> 16)&255)).$(((${_long} >> 8)&255)).$((${_long}&255))"
  fi
}

_cidr2long() {
  if [[ -n $1 && $1 =~ ^[0-9]+$ ]] && [[ $1 -ge 0 && $1 -le 32 ]]
  then
    echo -n $((~((1<<(32-$1))-1)&0xffffffff))
  fi
}

_is_cidr() {
  if [[ $# -eq 1 ]]
  then
    if [[ ${1} =~ ^(([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])\.){3}([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])/(3[012]|[12]?[0-9])$ ]]
    then
      return 0
    fi
  fi
  return 1
}

# only ssh-agent support
_host_config_user() {
local _user="${1}"
  if ! getent passwd "${_user}" &>/dev/null
  then
    useradd -s /bin/bash -m "${_user}"
  fi
  cd $(eval echo ~${_user})
  # custom ssh config (private use)
  if [[ -d /etc/ssh-pool ]]
  then
    ssh-add -L >"/etc/ssh-pool/${_user}"
  else
    if [[ ! -d .ssh ]]
    then
      mkdir -p -m 700 .ssh
    fi
    ssh-add -L >.ssh/authorized_keys
    chown -R ${_user}:${_user} .ssh
  fi
  gpasswd -a ${_user} libvirt
  # make sure home folder is accesible for libvirt (for Ubuntu 22.04 is not by default)
  chmod o+x .
}

_is_root_required() {
local _me=$(uname -s)
  _me="${_me,,}"
  case "${_me}" in
    cygwin*)
      return 1
      ;;
  esac
  return 0
}

_self_update() {
  if [[ $(id -u) -ne 0 ]]
  then
    if _is_root_required
    then
      if [[ -t 0 ]]
      then
        exec sudo $0 me:update
      else
        _abort_script "run me as root: {G}sudo $0 me:update"
      fi
    fi
  fi
  local _tmp="/usr/bin/.rskvm.download" _url="https://github.com/rjsocha/rskvm/releases/latest/download" _new
  command -v ssh-keygen &>/dev/null || _abort_script "{G}ssh-keygen{R} is required to verify the update"
  rm -f -- "${_tmp}" "${_tmp}.sig" "${_tmp}.signers"
  if ! curl --connect-timeout "${CURL_TIMEOUT}" -sfL -o "${_tmp}" "${_url}/rskvm" || ! curl --connect-timeout "${CURL_TIMEOUT}" -sfL -o "${_tmp}.sig" "${_url}/rskvm.sig"
  then
    rm -f -- "${_tmp}" "${_tmp}.sig"
    _abort_script "Unable to {G}self-update{R}!"
  fi
  printf 'rskvm %s\n' "${_RSKVM_SIGNER}" > "${_tmp}.signers"
  if ! ssh-keygen -Y verify -f "${_tmp}.signers" -I rskvm -n rskvm -s "${_tmp}.sig" < "${_tmp}" &>/dev/null
  then
    rm -f -- "${_tmp}" "${_tmp}.sig" "${_tmp}.signers"
    _abort_script "downloaded {G}rskvm{R} has no valid signature!"
  fi
  rm -f -- "${_tmp}.sig" "${_tmp}.signers"
  _new="$(sed -n 's/^_RSKVM_VERSION="\([0-9]\{14\}\)"$/\1/p' "${_tmp}" | head -n 1)"
  if [[ "$(head -n 1 "${_tmp}")" != "#!/bin/bash" ]] || [[ -z ${_new} ]] || ! bash -n "${_tmp}"
  then
    rm -f -- "${_tmp}"
    _abort_script "downloaded {G}rskvm{R} is not valid!"
  fi
  if [[ ${_new} -le ${_RSKVM_VERSION:-0} ]]
  then
    rm -f -- "${_tmp}"
    _printf "{G}rskvm{N} is up to date ({Y}%s{N})\n" "${_RSKVM_VERSION}"
    exit 0
  fi
  chmod +x "${_tmp}"
  mv -f -- "${_tmp}" /usr/bin/rskvm
  exec /usr/bin/rskvm me:install
}

_install() {
  if [[ -z $SCRIPT_DIR ]]
  then
    _abort_script "don't run me in inline mode..."
  fi
  if [[ $(id -u) -ne 0 ]]
  then
    if _is_root_required
    then
      if [[ -t 0 ]]
      then
        exec sudo bash $0 me:install
      else
        _abort_script "run me as root: {G}sudo $0 me:install"
      fi
    fi
  fi
  if [[ "$0" != "/usr/bin/rskvm" ]]
  then
    cp $0 /usr/bin/rskvm
    chmod +x /usr/bin/rskvm
  fi
  _printf "{G}INSTALL OK: {Y}$(rskvm me:version)\n"
  exit 0
}

_completion() {
  printf "%s\n" \
    '__rskvm_vm_action() {' \
    '  local _w' \
    '  for _w in ${COMP_WORDS[@]}' \
    '  do' \
    '    case ${_w} in' \
    '      --start|--stop|--delete|--query|--exists|--console|--view|--commit|--protect|--unprotect|--hide|--unhide)' \
    '        return 0' \
    '        ;;' \
    '    esac' \
    '  done' \
    '  return 1' \
    '}' \
    '' \
    '__rskvm_bash() {' \
    '  local cur prev words cword _nospace=0;' \
    '  declare -F _init_completion >/dev/null || return;' \
    '  _init_completion -s -n : || return;' \
    '  COMPREPLY=()' \
    '' \
    '  if [[ ${cword} -ge 2 && ${COMP_WORDS[1]} =~ ^-[cmg]$ ]]' \
    '  then' \
    '    local _e _pfx _list=""' \
    '    case "${COMP_WORDS[1]}" in' \
    '      -c)' \
    '        if [[ ${cur} =~ ^(\+|-)?host: ]]' \
    '        then' \
    '          _pfx="${cur%%host:*}host:"' \
    '          if [[ ${_pfx} != "+host:" ]]' \
    '          then' \
    '            for _e in $(find ~/.config/rskvm/host/ -maxdepth 1 -mindepth 1 -type d -printf "%f\n" 2>/dev/null)' \
    '            do' \
    '              _list+="${_pfx}${_e} "' \
    '            done' \
    '          fi' \
    '          [[ ${_pfx} == "-host:" ]] || _list+="${_pfx}me "' \
    '        else' \
    '          _list="list show show:me info ssh get:uri key -key auth:key auth:agent plotka -plotka user: port: arch: address: +host: host: -host: me: bridge: domain: mode:host mode:client --verbose"' \
    '        fi' \
    '        ;;' \
    '      -m)' \
    '        if [[ ${cur} =~ ^(\+|-)?profile: ]]' \
    '        then' \
    '          _pfx="${cur%%profile:*}profile:"' \
    '          for _e in $(find ~/.config/rskvm/vm/profile/ -maxdepth 1 -mindepth 1 -type d -printf "%f\n" 2>/dev/null)' \
    '          do' \
    '            _list+="${_pfx}${_e} "' \
    '          done' \
    '        else' \
    '          _list="list show get active push: profile: -profile: user: -user: group: -group: ssh-key: -ssh-key: generate-ssh-keys:on generate-ssh-keys:off --verbose"' \
    '        fi' \
    '        ;;' \
    '      -g)' \
    '        if [[ ${cur} == default-image:* ]]' \
    '        then' \
    '          for _e in $(find ~/.config/rskvm/image/master/ -maxdepth 1 -mindepth 1 -type d -printf "%f\n" 2>/dev/null)' \
    '          do' \
    '            _list+="default-image:${_e} "' \
    '          done' \
    '        else' \
    '          _list="ssh-vm-directory: default-image:"' \
    '        fi' \
    '        ;;' \
    '    esac' \
    '    COMPREPLY=($(compgen -W "${_list}" -- "${cur}"))' \
    '  elif [[ ${prev} == "--image-show" && ${cur::1} != "-" ]]' \
    '  then' \
    '    local _e _list=""' \
    '    if [[ ${cur} == *@* ]]' \
    '    then' \
    '      for _e in $(find ~/.config/rskvm/host/ -maxdepth 1 -mindepth 1 -type d -printf "%f\n" 2>/dev/null)' \
    '      do' \
    '        _list+="${cur%%@*}@${_e} "' \
    '      done' \
    '    else' \
    '      for _e in $(find ~/.config/rskvm/image/master/ ~/.config/rskvm/image/alias/by-name/ -maxdepth 1 -mindepth 1 -printf "%f\n" 2>/dev/null)' \
    '      do' \
    '        _list+="${_e} "' \
    '      done' \
    '      _nospace=1' \
    '    fi' \
    '    COMPREPLY=($(compgen -W "${_list}" -- "${cur}"))' \
    '  elif [[ ${cur::1} != "-" ]] && __rskvm_vm_action' \
    '  then' \
    '    local _vmd="" _host _vms=""' \
    '    { read -r _vmd < ~/.config/rskvm/config/ssh-vm-directory; } 2>/dev/null' \
    '    [[ -n ${_vmd} ]] || _vmd="vm.d"' \
    '    if [[ -d ~/.ssh/${_vmd} ]]' \
    '    then' \
    '      for _host in $(find ~/.ssh/${_vmd}/ -maxdepth 1 -mindepth 1 -type f -printf "%f\n")' \
    '      do' \
    '        _vms+="${_host} "' \
    '      done' \
    '    fi' \
    '    COMPREPLY=($(compgen -W "${_vms}" -- "${cur}"))' \
    '  elif [[ ${cur} =~ ^(\+?)([a-z][a-z0-9.-]+/[a-z0-9.-]+)@ ]] || [[ ${cur} =~ ^(\+?)([a-z][a-z0-9.-]+)@ ]]' \
    '  then' \
    '    local host hosts=() _spec="${BASH_REMATCH[1]}${BASH_REMATCH[2]}"' \
    '    for host in $(find ~/.config/rskvm/host/ -maxdepth 1 -mindepth 1 -type d -printf "%f\n")' \
    '    do' \
    '      hosts+="${_spec}@${host} "' \
    '    done' \
    '    COMPREPLY=($(compgen -W "${hosts}" -- "${cur}"))' \
    '    _nospace=1' \
    '  elif [[ ${cur} =~ ^(\+?)([a-z][a-z0-9.-]+)/ ]]' \
    '  then' \
    '    local ll xx=() _spec="${BASH_REMATCH[1]}${BASH_REMATCH[2]}"' \
    '    for ll in $(find ~/.config/rskvm/image/alias/by-name/ -maxdepth 1 -mindepth 1 -printf "%f\n")' \
    '    do' \
    '      xx+="${_spec}/${ll} "' \
    '    done' \
    '    COMPREPLY=($(compgen -W "${xx}" -- "${cur}"))' \
    '    _nospace=1' \
    '  elif [[ ${cword} -eq 1 && -n ${cur} && ( ${cur} == me:* || me: == "${cur}"* ) ]]' \
    '  then' \
    '    COMPREPLY=($(compgen -W "me:install me:update me:version me:completion" -- "${cur}"))' \
    '  elif [[ ${cur::2} == "--" ]]' \
    '  then' \
    '    local _o _opts="--help --usage --list --lq --verbose --explain --force --image-list --image-show --image-update --image-used --image-unused --create --wait --delete --query --exists --start --stop --console --view --pull --commit --protect --unprotect --hide --unhide --full --link --nested --boot --no-boot --no-config --vsock --uefi --bios --prefer-uefi --update --remote-update"' \
    '    for _o in ${COMP_WORDS[@]}' \
    '    do' \
    '      if [[ ${_o} == "--image-unused" ]]' \
    '      then' \
    '        _opts="${_opts} --purge"' \
    '        break' \
    '      fi' \
    '    done' \
    '    COMPREPLY=($(compgen -W "${_opts}" -- "${cur}"))' \
    '  elif [[ ${cur::1} == "-" || ${cur::1} == "?" ]]' \
    '  then' \
    '    local _pfx="${cur::1}" _vmd="" _host _hosts=""' \
    '    { read -r _vmd < ~/.config/rskvm/config/ssh-vm-directory; } 2>/dev/null' \
    '    [[ -n ${_vmd} ]] || _vmd="vm.d"' \
    '    if [[ -d ~/.ssh/${_vmd} ]]' \
    '    then' \
    '      for _host in $(find ~/.ssh/${_vmd}/ -maxdepth 1 -mindepth 1 -type f -printf "%f\n")' \
    '      do' \
    '        if [[ ${_pfx} == "-" && ${cword} -gt 1 ]]' \
    '        then' \
    '          local _n _c=0' \
    '          for _n in ${COMP_WORDS[@]}' \
    '          do' \
    '            if [[ ${_n} == "-${_host}" ]]' \
    '            then' \
    '              _c=1' \
    '              break' \
    '            fi' \
    '          done' \
    '          [[ ${_c} -eq 0 ]] || continue' \
    '        fi' \
    '        _hosts+="${_pfx}${_host} "' \
    '      done' \
    '    fi' \
    '    COMPREPLY=($(compgen -W "${_hosts}" -- "${cur}"))' \
    '  fi' \
    '' \
    '  if declare -F __ltrim_colon_completions >/dev/null' \
    '  then' \
    '    __ltrim_colon_completions "${cur}"' \
    '  fi' \
    '  [[ ${#COMPREPLY[@]} -ne 1 || ${COMPREPLY[0]} != *: ]] || _nospace=1' \
    '  [[ ${_nospace} -eq 0 ]] || compopt -o nospace' \
    '}' \
    'complete -F __rskvm_bash rskvm'
}

_check_runtime() {
  command -v virt-install &>/dev/null || _abort_script "{G}virt-install{R} is required..."
  command -v curl &>/dev/null || _abort_script "{G}curl{R} is required..."
  command -v ssh &>/dev/null || _abort_script "{G}ssh{R} is required..."
  command -v jq &>/dev/null || _abort_script "{G}jq{R} is required..."
  command -v zstdmt &>/dev/null || _abort_script "{G}zstdmt{R} is required..."
}

_show_backing_templates() {
local _host="${1}" _image _backing
  for _image in $(find "${VM_STORAGE}" -type f -printf "%P\n")
  do
    if _backing=$(LANG=C qemu-img info --force-share --output=json "${VM_STORAGE}/${_image}" | jq -er '."full-backing-filename"')
    then
      echo  "${_image} ${_backing#${TEMPLATES}/}"
    fi
  done
}

_show_unused_templates() {
local _template _image _byhash _rel
  IFS=$'\t\n'
  declare -A used=()
  declare -a remove=()
  _byhash="${CONFIG}/image/alias/by-hash"
  for _image in $(find "${VM_STORAGE}" -type f -printf "%P\n")
  do
    if _backing=$(LANG=C qemu-img info --force-share --output=json "${VM_STORAGE}/${_image}" | jq -er '."full-backing-filename"')
    then
      _backing="$(basename "${_backing}")"
      used[${_backing}]="used"
    fi
  done
  for _image in $(find "${TEMPLATES}" -maxdepth 1 -mindepth 1 -type d -printf "%P\n")
  do
    for _template in $(find "${TEMPLATES}/${_image}" -maxdepth 1 -mindepth 1 -type f -printf "%P\n")
    do
      [[ -z ${used[${_template}]+used} ]] || continue
      [[ ! -L ${_byhash}/${_template} ]] || continue
      remove+=( "${TEMPLATES}/${_image}/${_template}" )
      _rel="${TEMPLATES}"
      if [[ ${_rel} =~ ^${HOME}(/|$) ]]
      then
        _rel="~${_rel#${HOME}}"
      fi
      [[ -n ${1:-} ]] || printf -- "%s/%s/%s\n" "${_rel}" "${_image}" "${_template}"
    done
  done
  if [[ ${1:-} == "--purge" ]]
  then
    for _template in "${remove[@]}"
    do
      rm -f -- "${_template}"
    done
    find "${TEMPLATES}" -mindepth 1 -empty -type d -delete
  fi
  exit
}

main() {
local _val
  case "${1,,}" in
    transfer:was-ok)
      _printf " >>>> {+} {G}the transfer is successful{N} <<<<\n"
      exit 0
      ;;
    host-config-user:*)
      _host_config_user ${1#*:}
      exit
      ;;
    --setup-host)
      shift
      _setup_host "$@"
      exit
      ;;
    -c)
      shift
      _config_host "$@"
      exit
      ;;
    -m)
      shift
      _config_vm "$@"
      exit
      ;;
    -g)
      shift
      _config_rskvm "$@"
      exit
      ;;
    --image-show)
      shift
      _vm_show_image "$@"
      exit
      ;;
    --image-used)
      shift
      _show_backing_templates "$@"
      exit
      ;;
    --image-unused)
      shift
      _show_unused_templates "$@"
      ;;
  esac
  _vm_manager "$@"
}

trap '_trap_error $?' ERR

[[ -n ${BASH_SOURCE[0]} ]] && SCRIPT_DIR=$(dirname "$(readlink -f ${BASH_SOURCE[0]})")

_check_var -q HOME
CONFIG="$HOME/.config/$ME"
declare -A _runtime

export TEMPLATES=$(_config_template_location)
export VM_STORAGE=$(_config_storage_location)

export LANG=C
export LC_ALL=C

_IMAGE_REFRESHED=0
#PAYLOAD
#/PAYLOAD

if [[ "$1" == "me:completion" ]]; then
  _completion
  exit 0
fi

_check_runtime

if [[ "$1" == "me:install" ]]; then
  _install
fi

if [[ "$1" == "me:update" ]]; then
  _self_update
fi

if [[ -z ${_RSKVM_VERSION} ]]; then
  _abort_script "missing {G}\$_RSKVM_VERSION"
fi

if [[ "$1" == "me:version" ]]; then
  _print_line "${_RSKVM_VERSION}"
  exit 0
fi

if [[ -x /usr/bin/rskvm ]]; then
  if _ver="$(/usr/bin/rskvm me:version)"; then
    if [[ ${_ver} -lt ${_RSKVM_VERSION} ]]; then
      _abort_script "older version (${_ver}) of rskvm detected! Please run: {G}$0 me:install"
    fi
  else
    _abort_script "older version of rskvm detected! Please run: {G}$0 me:install"
  fi
else
  _abort_script "rskvm is not properly installed! Please run: {G}$0 me:install"
fi

main "$@"
