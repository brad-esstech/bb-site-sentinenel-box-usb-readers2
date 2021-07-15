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

reader_online(PCProxLib, "ingress")

abort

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