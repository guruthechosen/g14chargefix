#!/bin/sh
set -e
cd "$(dirname "$0")"
# Remove the earlier udev re-apply fix if it's installed.
sudo rm -f /usr/local/bin/asus-reapply-charge-limit /etc/udev/rules.d/99-asus-charge-limit.rules
sudo udevadm control --reload
sudo install -m 755 asus-enforce-charge-limit /usr/local/bin/asus-enforce-charge-limit
sudo install -m 644 asus-charge-limit.service /etc/systemd/system/asus-charge-limit.service
sudo systemctl daemon-reload
sudo systemctl enable asus-charge-limit.service
sudo systemctl restart asus-charge-limit.service
systemctl --no-pager status asus-charge-limit.service | head -3
echo "Installed. When it stops charging it logs to: journalctl -t asus-charge-limit -n 5"
