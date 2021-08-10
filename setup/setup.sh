# Upgrade all the things!
sudo apt-get update && sudo apt-get -y upgrade

# Install required libraries
sudo apt-get install -y ruby-bundler build-essential ruby-dev libevdev-dev libevdev-tools libudev0 python3-pip python3-rpi.gpio redis-server monit

# Set timezone
sudo timedatectl set-timezone Australia/Perth

# Install Ruby libraries
cd ~/site-sentinel-box-usb-readers
bundle install

# copy config files
cp config.rb.example config.rb
cp config.py.example config.py

# Setup cron job for access list download
sudo systemctl enable cron
line="*/1 * * * * /usr/bin/ruby /home/ubuntu/site-sentinel-box-usb-readers/get_access_list.rb"
(crontab -u ubuntu -l; echo "$line" ) | crontab -u ubuntu -

# Required for Python to access GPIO ports
sudo chmod og+rwx /dev/gpio*

# Allow access to input devices (probably not needed now?)
# sudo usermod -a -G input ubuntu

# Allow access to readers
sudo cp ~/home/ubuntu/site-sentinel-box-usb-readers/setup/rfideas.rules /etc/udev/rules.d/rfideas.rules
udevadm trigger

# Set up services
sudo cp ~/home/ubuntu/site-sentinel-box-usb-readers/setup/reader_ingress.service /etc/systemd/system/reader_ingress.service
sudo cp ~/home/ubuntu/site-sentinel-box-usb-readers/setup/reader_egress.service /etc/systemd/system/reader_egress.service
sudo cp ~/home/ubuntu/site-sentinel-box-usb-readers/setup/sidekiq.service /etc/systemd/system/sidekiq.service

# Load, enable and start services
sudo systemctl daemon-reload
sudo systemctl enable reader_ingress.service
sudo systemctl enable reader_egress.service
sudo systemctl enable sidekiq.service

# Setup monit
sudo cp ~/home/ubuntu/site-sentinel-box-usb-readers/setup/monitrc /etc/monit/monitrc
sudo chmod 0700 /etc/monit/monitrc
sudo service monit restart