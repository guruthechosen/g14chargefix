# g14chargefix

Makes an ASUS ROG Zephyrus G14 stop charging at its battery charge limit on Linux. A small background service watches the battery and steps in if it's still charging once it reaches the limit.

Tested on a GA403WW (BIOS 310) on Arch-based Linux with asusctl 6.5.0. It should be safe to try on other ASUS laptops that use `BAT1` and `ACAD`, but it hasn't been tested on them.

## The problem

You set a limit such as 85% in ROG Control Center, but the battery charges past it.

Nothing looks wrong when you check. `asusctl battery info` and `charge_control_end_threshold` both report 85%, because they show the last value sent to the firmware, not what the firmware is actually doing.

What testing showed:

- With the limit set to 85% while the battery was at 71% and plugged in, it charged straight past 85% and reached 93%.
- At 93%, re-sending 85% or lowering it to 84% changed nothing.
- At 93%, lowering it to 80% stopped charging within seconds. It stayed stopped after the limit went back to 85%.
- Going from 100% to 85% at 93% also stopped charging.
- Plugged in at 85% with the limit at 85%, the battery held for about 17 hours.

So the firmware reacts to some limit changes but can miss the moment the battery climbs through the limit. The exact firmware rule isn't known.

An earlier version of this fix re-sent the limit each time the charger was plugged in. That didn't stop the overshoot, and the installer now removes it.

## How the fix works

Once a minute, the service checks whether the charger is connected and the battery is still drawing current at or above the limit. If it is, the service:

1. Writes a limit 25 points lower (but not below 20).
2. Waits 5 seconds.
3. Writes your limit back.
4. Logs what it did to the system journal.

The service doesn't store a limit of its own. It follows whatever is currently set, so you can keep changing the limit the usual way. It does nothing when the limit is 100%.

## Requirements

- `asusctl` and its `asusd` service, which restores your limit at boot
- A battery at `BAT1` and a charger at `ACAD`. Check with `ls /sys/class/power_supply/`. If your names differ, edit `asus-enforce-charge-limit`.

## Install

```
git clone https://github.com/guruthechosen/g14chargefix.git
cd g14chargefix
./install.sh
```

The installer needs `sudo`. It takes effect immediately, with no reboot, and adds these two files:

- `/usr/local/bin/asus-enforce-charge-limit`
- `/etc/systemd/system/asus-charge-limit.service`

## Usage

There's nothing to run day to day. Set your limit in ROG Control Center, or with:

```
asusctl battery limit 85
```

The limit stops charging but doesn't drain the battery. If the battery is already above the limit, it stays there until you use it on battery and it drops below the limit.

If you edit the script later, run `./install.sh` again to install the new copy.

## Check that it works

See that the service is running:

```
systemctl status asus-charge-limit
```

Then drain the battery below your limit, plug in, and check again once it reaches the limit:

```
journalctl -t asus-charge-limit -n 5
cat /sys/class/power_supply/BAT1/current_now
```

You should see a line like this, and a current close to `0`:

```
stopped charging at 85% (limit 85%)
```

Use `current_now` instead of the `status` file, which can say `Charging` while no current is flowing.

## Things to know

- **The limit can drop briefly.** For about 5 seconds, `asusctl battery info` and ROG Control Center may show the lower value. asusd probably saves that value too, so a crash during those 5 seconds could leave the lower limit in place. If that happens, set your limit again.
- **It can creep up slightly across reboots.** The limit appears to reset to 100% at each boot until asusd restores it, so a plugged-in battery can gain a little before charging stops. One laptop went from 90% to 93% over several days of reboots.
- **`status` is unreliable while holding.** It can say `Charging` when no current is flowing, and a desktop battery indicator may show the same.
- **It can overshoot slightly.** The service checks once a minute, so the battery can go a little past the limit before it stops.
- **You can see the last 24 hours of battery percentage** without root, to check whether it went past the limit. Each entry is a Unix timestamp, the percentage, and a state code (`1` charging, `2` discharging, `4` full):

  ```
  gdbus call --system --dest org.freedesktop.UPower \
    --object-path /org/freedesktop/UPower/devices/battery_BAT1 \
    --method org.freedesktop.UPower.Device.GetHistory charge 86400 100
  ```

## Status

- **Confirmed:** in a real charge from 59%, the service stopped the battery at 85% with the limit at 85%, and it held there for 10 hours while plugged in. This has been tested on one full charge so far.
- **Confirmed:** lowering the limit stops charging while the battery is above it, and it stays stopped after the limit is put back.

## Uninstall

```
sudo systemctl disable --now asus-charge-limit
sudo rm /usr/local/bin/asus-enforce-charge-limit /etc/systemd/system/asus-charge-limit.service
sudo systemctl daemon-reload
```
