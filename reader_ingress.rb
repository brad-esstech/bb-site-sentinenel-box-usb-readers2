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

usb_only = set_device_type_to_usb
if usb_only == false
  @log.error "Could not set PCProxLib device types to USB only!"
  abort
end

@log.info "Connecting to reader via SDK..."

@log.info "Searching for reader with ESN of #{INGRESS_CARD_READER_ESN}..."
ingress_reader_id = find_device(INGRESS_CARD_READER_ESN)

if ingress_reader_id == nil
  @log.error "Couldn't find reader with ESN of #{INGRESS_CARD_READER_ESN}!"
  abort
end

@log.info "Reader ##{ingress_reader_id} has an ESN of #{INGRESS_CARD_READER_ESN}!"

set_active_device(ingress_reader_id)
@log.info "Connected to reader."

@log.info "Sending two beeps to show reader is online..."
reader_online(PCProxLib, "ingress")
@log.info "Beeps sent."

time_to_quit = false

until time_to_quit == true
  card = read_card
  sleep 0.25
  if card != 0
    @log.info "Found card: #{card}..."
    unless card.to_s.empty?
      if need_access_list_update(@access_list[:modified])
        @log.debug "Access list on disk is new - refresh..."
        @access_list = get_access_list
      else
        @log.debug "Access list on disk is up to date..."
      end  
      verify_card_access(card, @access_list[:access_list], "in")
    end
  end

  trap "SIGINT" do
    PCProxLib.USBDisconnect() # disconnect all USB readers
    exit
  end
end