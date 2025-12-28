#!/usr/bin/env bash
set -euo pipefail

# Login to iDRAC-style API, extract QSESSIONID cookie and CSRFToken, then
# show how to make an authenticated PUT request with both.

HOST="192.168.10.97"
BASE_URL="https://${HOST}"
USERNAME="root"
PASSWORD="calvin"

COOKIE_JAR="/tmp/idrac_cookie_${HOST}.jar"

login() {
	printf 'Logging in to %s\n' "$BASE_URL"

	local hdr_file body_file
	hdr_file=$(mktemp)
	body_file=$(mktemp)

	# Capture headers + body in separate files to avoid parsing issues with CRLF.
	curl -ks \
		-D "$hdr_file" \
		-o "$body_file" \
		-c "$COOKIE_JAR" \
		-H 'Content-Type: application/x-www-form-urlencoded' \
		-d "username=${USERNAME}&password=${PASSWORD}" \
		"$BASE_URL/api/session"

	# Extract CSRFToken from JSON body.
	local csrf_token
	csrf_token=$(jq -r '.CSRFToken // empty' "$body_file")

	# Extract QSESSIONID from cookie jar (preferred) or headers.
	local qsessionid
	qsessionid=$(awk -v host_lower="$(printf '%s' "$HOST" | tr '[:upper:]' '[:lower:]')" 'tolower($1)==host_lower && $7=="QSESSIONID" {print $8}' "$COOKIE_JAR")
	if [[ -z "$qsessionid" ]]; then
		qsessionid=$(tr -d '\r' < "$hdr_file" | awk '/^Set-Cookie:/ && /QSESSIONID/ {match($0, /QSESSIONID=([^;]+)/, a); if(a[1] != "") {print a[1]; exit}}')
	fi

	if [[ -z "$csrf_token" || -z "$qsessionid" ]]; then
		printf 'Failed to obtain CSRF token or QSESSIONID.\n' >&2
		printf '--- Debug headers ---\n' >&2
		sed 's/^/  /' "$hdr_file" >&2
		printf '--- Debug body ---\n' >&2
		sed 's/^/  /' "$body_file" >&2
		return 1
	fi

	printf 'CSRFToken: %s\n' "$csrf_token"
	printf 'QSESSIONID: %s\n' "$qsessionid"

	CSRF_TOKEN="$csrf_token"
}

put_fan_ctrl_mode() {
	# Sets fan control mode. ctrl_mode: 0=auto, 1=manual (as observed on many BMCs).
	if [[ -z "${CSRF_TOKEN:-}" ]]; then
		printf 'Call login first to populate CSRF_TOKEN.\n' >&2
		return 1
	fi

	local ctrl_mode=${1:-0}
	local target="$BASE_URL/api/GooxiMisc/FanCtrlMode"
	local payload
	payload=$(jq -nc --argjson mode "$ctrl_mode" '{ctrl_mode: $mode}')

	printf 'Sending PUT to %s with ctrl_mode=%s\n' "$target" "$ctrl_mode"
	curl -ks -X PUT \
		-b "$COOKIE_JAR" \
		-H "x-csrftoken: $CSRF_TOKEN" \
		-H 'Content-Type: application/json' \
		-H 'Accept: application/json' \
		-d "$payload" \
		"$target"
	printf '\n'
}

put_fan_duty() {
	# Sets fan duty cycle for a specific fan index.
	if [[ -z "${CSRF_TOKEN:-}" ]]; then
		printf 'Call login first to populate CSRF_TOKEN.\n' >&2
		return 1
	fi

	local duty_cycle=${1:-26}
	local fan_num=${2:-11}
	local target="$BASE_URL/api/GooxiMisc/fan"
	local payload
	payload=$(jq -nc --arg duty "$duty_cycle" --argjson fan "$fan_num" '{duty_cycle: $duty, fan_num: $fan}')

	printf 'Sending PUT to %s with duty_cycle=%s fan_num=%s\n' "$target" "$duty_cycle" "$fan_num"
	curl -ks -X PUT \
		-b "$COOKIE_JAR" \
		-H "x-csrftoken: $CSRF_TOKEN" \
		-H 'Content-Type: application/json' \
		-H 'Accept: application/json' \
		-d "$payload" \
		"$target"
	printf '\n'
}

main() {
	command -v jq >/dev/null 2>&1 || { printf 'jq is required.\n' >&2; exit 1; }
	login
	# Uncomment to set fan control mode after login (default ctrl_mode=0 auto).
	put_fan_ctrl_mode 0
	# Uncomment to set duty cycle for fan_num (defaults shown).
	# put_fan_duty 26 11
}

main "$@"
