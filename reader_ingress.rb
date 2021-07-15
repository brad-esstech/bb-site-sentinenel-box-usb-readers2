#!/usr/bin/env ruby

require_relative 'config.rb' # site config
require_relative 'common.rb' # common functions
require_relative 'worker.rb' # sidekiq workers

@log = Logger.new('/home/ubuntu/site-sentinel-box-usb-readers/log/ingress.txt', 'daily')
@log.datetime_format = "%d-%m-%Y %H:%M:%S"

@log.info "-------------------------------------------"
@log.info "Starting..."

# initial load of access list
@log.info "Getting access list..."
@access_list = get_access_list
@log.info "Got access list."

# initialise port for reading card data via evdev
@log.debug "Opening ingress_card_reader (#{INGRESS_CARD_READER})..."
ingress_card_reader = Evdev.new(INGRESS_CARD_READER)
ingress_card_reader.grab
@log.info "Grabbed ingress_card_reader via evdev."

@log.info "Connecting to reader via SDK..."
# TODO - need to connect to right reader!
PCProxLib.usbConnect()
@log.info "Connected to reader."

@log.info "Sending two beeps to show reader is online..."
reader_online(PCProxLib, "ingress")
@log.info "Beeps sent."

abort

time_to_quit = false

until time_to_quit == true

  read_input = true
  uid = 0

  while read_input
    begin
      keyboard.handle_event
    rescue Evdev::AwaitEvent
      Kernel.select([keyboard.event_channel])
      retry
    end
  end
  puts card






  trap "SIGINT" do
    ingress_card_reader.ungrab
    PCProxLib.USBDisconnect() # disconnect all USB readers
    exit
  end
end