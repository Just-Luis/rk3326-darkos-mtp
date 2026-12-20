#!/bin/bash
# Restart USB MTP + RNDIS composite gadget (useful after unplugging/replugging)
sudo systemctl restart usb-composite.service
sleep 2
