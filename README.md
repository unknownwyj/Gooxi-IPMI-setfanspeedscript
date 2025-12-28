# setfanspeedIPMI

Helper script to log into a Gooxi/Dell-style BMC API, grab the session cookie and CSRF token, then adjust fan settings.

## Requirements
- bash
- curl
- jq

## Configuration
Edit `script.sh`:
- `HOST` (IP or hostname of the BMC)
- `USERNAME` and `PASSWORD`

## What it does
1. POSTs to `/api/session` with form credentials.
2. Captures `QSESSIONID` (cookie) and `CSRFToken` from the response.
3. Provides helpers:
   - `put_fan_ctrl_mode <mode>`: `0` auto, `1` manual.
   - `put_fan_duty <duty_cycle> <fan_num>`: sets duty for a specific fan.

## Usage
```bash
# log in and set control mode to auto (0)
bash script.sh

# or, enable manual and set duty to 26 on fan 11
HOST=192.168.10.97 USERNAME=root PASSWORD=calvin \
  bash -c 'source ./script.sh'
# inside script.sh, uncomment/adjust the calls in main(), e.g.:
# put_fan_ctrl_mode 1
# put_fan_duty 26 11
```

## Notes
- Script uses `curl -k` to allow self-signed HTTPS on the BMC.
- Cookie jar is stored at `/tmp/idrac_cookie_<HOST>.jar`.
- If authentication fails, the script prints headers/body to help troubleshoot.
