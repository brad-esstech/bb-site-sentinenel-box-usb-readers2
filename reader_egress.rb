#!/usr/bin/env ruby

require_relative 'config.rb' # site config
require_relative 'common.rb' # common functions
require_relative 'worker.rb' # sidekiq workers

@log = Logger.new('/home/ubuntu/site-sentinel-box-usb-readers/log/egress.txt', 'daily')
@log.datetime_format = "%d-%m-%Y %H:%M:%S"

# initial load of access list
@log.info "Getting access list..."
@access_list = get_access_list

#puts @access_list[:modified]
#puts @access_list[:access_list]

# initialise port
@log.debug "Opening egress_card_reader (port #{EGRESS_CARD_READER_PORT})..."
card_reader = SerialPort.new(EGRESS_CARD_READER_PORT, BAUD_RATE, DATA_BITS, STOP_BITS, SerialPort::NONE)

@log.info "-------------------------------------------"
@log.info "Starting..."

reader_online(card_reader, "egress")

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
    verify_card_access(card_reader, card, @access_list[:access_list], "out")
  end

  trap "SIGINT" do
    card_reader.close
    exit
  end
end