#!/usr/bin/env ruby

require_relative 'config.rb' # site config
require_relative 'common.rb' # common functions
require_relative 'worker.rb' # sidekiq workers

@log = Logger.new('/home/ubuntu/site-sentinel-box-usb-readers/log/ingress.txt', 'daily')
@log.datetime_format = "%d-%m-%Y %H:%M:%S"

@log.info "-------------------------------------------"
@log.info "Starting..."

# setup scheduler to reconnect to USB readers every hour
scheduler = Rufus::Scheduler.new
scheduler.every '1h' do
  @log.debug "Running scheduled reconnection to reader..."
  starting = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  initialise_and_connect_to_reader
  ending = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  elapsed = ending - starting
  @log.info "Elapsed: #{elapsed}"
end

# initial load of access list
@log.info "Getting access list..."
@access_list = get_access_list
@log.info "Got access list."

# initial connection to reader
initialise_and_connect_to_ingress_reader

@log.info "Sending two beeps to show reader is online..."
reader_online(PCProxLib, "ingress")
@log.info "Beeps sent."

time_to_quit = false

until time_to_quit == true
  begin
    # try to get ESN from the reader, to ensure it's still connected      
    esn = get_esn
  rescue => e
    @log.warning "Error connecting to reader!"
    @log.warning "Error class: #{e.class}"
    @log.warning "Error: #{e.message}"
    @log.warning "Error: #{e.trace}"
    # reconnect to reader
    initialise_and_connect_to_ingress_reader
  end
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