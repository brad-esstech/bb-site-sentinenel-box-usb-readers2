#!/usr/bin/env ruby

require_relative 'config.rb' # site config
require_relative 'common.rb' # common functions
require_relative 'worker.rb' # sidekiq workers

@log = Logger.new('/home/ubuntu/site-sentinel-box-usb-readers/log/ingress.txt', 'daily')
@log.datetime_format = "%d-%m-%Y %H:%M:%S"

# initial load of access list
@log.info "Getting access list..."
@access_list = get_access_list

# initialise port for reading via evdev
@log.debug "Opening ingress_card_reader (#{INGRESS_CARD_READER})..."
card_reader = Evdev.new(INGRESS_CARD_READER)
card_reader.grab

@log.info "-------------------------------------------"
@log.info "Starting..."

# TODO - need to connect to right reader!
ingress_reader = PCProxLib.usbConnect()

ingress_reader.BeepNow(3, false)

abort

reader_online(card_reader, "ingress")

time_to_quit = false

until time_to_quit == true
  card = get_card(card_reader).to_s
  unless card.empty?
    if need_access_list_update(@access_list[:modified])
      @log.debug "Access list on disk is new - refresh..."
      @access_list = get_access_list
    else
      @log.debug "Access list on disk is up to date..."
    end  
    verify_card_access(card_reader, card, @access_list[:access_list], "in")
  end

  trap "SIGINT" do
    card_reader.close
    exit
  end
end