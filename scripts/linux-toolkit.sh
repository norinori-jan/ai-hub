#!/usr/bin/env bash
# AI-HUB Linux toolkit: read-only investigation helpers (bash 4+).
# Load into the current shell:   . ./scripts/linux-toolkit.sh
# List the functions:            hub_help
# Nothing here changes system settings. Output can contain personal information:
# save results only to restricted folders.

hub_help() {
  cat <<'HELP'
hub_now                      UTC time, user and host (start of every record)
hub_failed_logins [N]        Failed SSH password attempts: top N sources (default 20)
hub_logins [N]               Last N logins (default 20)
hub_listening                Listening TCP/UDP ports with process names (sudo for names)
hub_connections              Established TCP connections with process names
hub_proc_tree                Processes with parent, user, elapsed time (forest view)
hub_persistence              cron jobs, systemd timers, enabled services
hub_users                    UID 0 accounts, sudo/wheel members, login shells
hub_recent_files PATH [MIN] [N]  Files changed in the last MIN minutes (default 1440), top N
hub_hash FILE...             SHA256 of files
hub_disk PATH [N]            Largest sub-folders under PATH
hub_port HOST PORT [SEC]     Test whether a TCP port is reachable
hub_cert HOST [PORT]         Server certificate subject, issuer, dates
hub_ssh_keys                 authorized_keys per user with key fingerprints
hub_suid [PATH]              Files with the setuid bit under PATH (default /usr /bin /sbin /opt)
hub_sudo_log [N]             Recent sudo use from the auth log or journal (default 30)
hub_firewall                 Firewall rules (ufw, nftables or iptables, whichever exists)
hub_record NAME COMMAND...   Run a command and save time, user, command, output and hash
HELP
}

hub_now() {
  printf 'utc   : %s\nlocal : %s\nuser  : %s\nhost  : %s\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(date +%Y-%m-%dT%H:%M:%S%z)" "$(id -un)" "$(hostname)"
}

_hub_authlog() {
  if [ -r /var/log/auth.log ]; then echo /var/log/auth.log
  elif [ -r /var/log/secure ]; then echo /var/log/secure
  else echo ""; fi
}

hub_failed_logins() {
  local n="${1:-20}" log
  case "$n" in ''|*[!0-9]*) echo "N must be a number" >&2; return 2;; esac
  log="$(_hub_authlog)"
  if [ -n "$log" ]; then
    grep -a 'Failed password' "$log" | awk '{ for (i = 1; i <= NF; i++) if ($i == "from") { print $(i + 1); break } }' \
      | sort | uniq -c | sort -rn | head -n "$n"
  elif command -v journalctl >/dev/null 2>&1; then
    journalctl -q -u ssh -u sshd --no-pager 2>/dev/null | grep -a 'Failed password' \
      | awk '{ for (i = 1; i <= NF; i++) if ($i == "from") { print $(i + 1); break } }' | sort | uniq -c | sort -rn | head -n "$n"
  else
    echo "No readable auth log. Try with sudo." >&2; return 1
  fi
}

hub_logins() {
  local n="${1:-20}"
  case "$n" in ''|*[!0-9]*) echo "N must be a number" >&2; return 2;; esac
  if command -v last >/dev/null 2>&1; then last -n "$n"; else echo "last is not installed" >&2; return 1; fi
}

hub_listening() {
  if command -v ss >/dev/null 2>&1; then ss -tulpn; else netstat -tulpn; fi
}

hub_connections() {
  if command -v ss >/dev/null 2>&1; then ss -tnp state established; else netstat -tnp 2>/dev/null | grep ESTABLISHED; fi
}

hub_proc_tree() {
  ps -eo pid,ppid,user,etime,cmd --forest
}

hub_persistence() {
  echo '--- /etc/crontab and /etc/cron.d'
  cat /etc/crontab 2>/dev/null; ls -l /etc/cron.d 2>/dev/null
  echo '--- user crontabs (needs root for other users)'
  local u
  for u in $(cut -d: -f1 /etc/passwd); do
    crontab -l -u "$u" 2>/dev/null | sed "s/^/[$u] /"
  done
  echo '--- systemd timers'
  if command -v systemctl >/dev/null 2>&1; then
    systemctl list-timers --all --no-pager 2>/dev/null
    echo '--- enabled services'
    systemctl list-unit-files --type=service --state=enabled --no-pager 2>/dev/null
  fi
}

hub_users() {
  echo '--- UID 0 accounts'
  awk -F: '$3 == 0 { print $1 }' /etc/passwd
  echo '--- sudo / wheel / admin group members'
  getent group sudo wheel admin 2>/dev/null
  echo '--- accounts with a login shell'
  awk -F: '$7 !~ /(nologin|false|sync|shutdown|halt)$/ { print $1 " " $7 }' /etc/passwd
}

hub_recent_files() {
  local p="$1" m="${2:-1440}" n="${3:-100}"
  [ -n "$p" ] || { echo "usage: hub_recent_files PATH [MIN] [N]" >&2; return 2; }
  [ -d "$p" ] || { echo "not a directory: $p" >&2; return 1; }
  case "$m$n" in *[!0-9]*) echo "MIN and N must be numbers" >&2; return 2;; esac
  find "$p" -xdev -type f -mmin "-$m" -printf '%TY-%Tm-%Td %TH:%TM  %s  %p\n' 2>/dev/null | sort -r | head -n "$n"
}

hub_hash() {
  [ "$#" -ge 1 ] || { echo "usage: hub_hash FILE..." >&2; return 2; }
  sha256sum -- "$@"
}

hub_disk() {
  local p="$1" n="${2:-15}"
  [ -d "$p" ] || { echo "not a directory: $p" >&2; return 1; }
  du -xk --max-depth=1 "$p" 2>/dev/null | sort -rn | head -n "$n" | awk '{ printf "%10.1f MB  %s\n", $1 / 1024, $2 }'
}

hub_port() {
  local h="$1" p="$2" t="${3:-3}"
  [ -n "$h" ] && [ -n "$p" ] || { echo "usage: hub_port HOST PORT [SEC]" >&2; return 2; }
  if timeout "$t" bash -c "exec 3<>/dev/tcp/$h/$p" 2>/dev/null; then
    echo "reachable: $h:$p"
  else
    echo "NOT reachable: $h:$p (timeout ${t}s or refused)"; return 1
  fi
}

hub_cert() {
  local h="$1" p="${2:-443}"
  [ -n "$h" ] || { echo "usage: hub_cert HOST [PORT]" >&2; return 2; }
  command -v openssl >/dev/null 2>&1 || { echo "openssl is not installed" >&2; return 1; }
  echo | openssl s_client -connect "$h:$p" -servername "$h" 2>/dev/null | openssl x509 -noout -subject -issuer -dates
}

hub_ssh_keys() {
  local h f
  while IFS=: read -r u _ _ _ _ h _; do
    f="$h/.ssh/authorized_keys"
    if [ -r "$f" ]; then
      echo "--- $u: $f"
      ssh-keygen -lf "$f" 2>/dev/null || cat "$f" | cut -c1-80
    fi
  done < /etc/passwd
}

hub_suid() {
  local p="${1:-/usr /bin /sbin /opt}"
  # shellcheck disable=SC2086
  find $p -xdev -type f -perm -4000 -printf '%u %m %p\n' 2>/dev/null | sort -k3
}

hub_sudo_log() {
  local n="${1:-30}"
  case "$n" in ''|*[!0-9]*) echo 'N must be a number' >&2; return 2;; esac
  if [ -r /var/log/auth.log ]; then grep -a 'sudo:' /var/log/auth.log | tail -n "$n"
  elif [ -r /var/log/secure ]; then grep -a 'sudo:' /var/log/secure | tail -n "$n"
  elif command -v journalctl >/dev/null 2>&1; then journalctl _COMM=sudo --no-pager -n "$n" 2>/dev/null
  else echo 'no readable log (try sudo)' >&2; return 1; fi
}

hub_firewall() {
  if command -v ufw >/dev/null 2>&1; then ufw status verbose 2>/dev/null
  elif command -v nft >/dev/null 2>&1; then nft list ruleset 2>/dev/null
  elif command -v iptables >/dev/null 2>&1; then iptables -S 2>/dev/null
  else echo 'no firewall tool found' >&2; return 1; fi
}

hub_record() {
  local name="$1"; shift
  case "$name" in ''|*[!A-Za-z0-9_-]*) echo "usage: hub_record NAME COMMAND... (NAME: letters, digits, _ -)" >&2; return 2;; esac
  [ "$#" -ge 1 ] || { echo "usage: hub_record NAME COMMAND..." >&2; return 2; }
  local dir="${HUB_RECORD_DIR:-$HOME/hub-records}" stamp file
  mkdir -p "$dir" && chmod 700 "$dir"
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  file="$dir/$stamp-$name.txt"
  {
    echo "time_utc : $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "user     : $(id -un)"
    echo "host     : $(hostname)"
    echo "command  : $*"
    echo "----------"
    "$@" 2>&1
  } | tee "$file"
  chmod 600 "$file"
  ( cd "$dir" && sha256sum "$(basename "$file")" >> SHA256-manifest.txt )
  echo "saved: $file"
  echo "sha256: $(sha256sum "$file" | awk '{ print $1 }')"
}
