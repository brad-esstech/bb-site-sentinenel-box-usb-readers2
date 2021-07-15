require 'logger'
require 'bcrypt'
require 'json'
require 'httparty'
require 'bugsnag'
require 'evdev'
require 'ffi'

# Bugsnag config
# Bugsnag.configure do |config|
#   config.api_key = BUGSNAG_API_KEY
# end

# We need to talk to the reader
module PCProxLib
  extend FFI::Library
  ffi_lib File.expand_path('lib/32/libhidapi-hidraw.so.0')
  ffi_lib File.expand_path('lib/32/libpcProxAPI.so')
  attach_function :usbConnect, [], :short
  attach_function :USBDisconnect, [], :short
  attach_function :BeepNow, [:int, :bool], :bool
end

at_exit do
  if $!
    Bugsnag.notify($!)
  end
end
# end Bugsnag config

def get_access_list
  until File.exist? ACCESS_LIST
    @log.error "Access list #{ACCESS_LIST} does not exist... waiting 3 seconds..."
   sleep(3)
  end
  raw = File.read(ACCESS_LIST) # contents of file
  modified = File.mtime(ACCESS_LIST) # modified date/time
  @log.debug "Got access list."
  parsed_data = JSON.parse(raw)
  access_list = parsed_data["data"]
  @log.debug "Parsed access list."  
  {
    access_list: access_list,
    modified: modified
  }
end

def need_access_list_update(last_modified)
  until File.exist? ACCESS_LIST
    @log.error "Access list #{ACCESS_LIST} does not exist... waiting 3 seconds..."
   sleep(3)
  end
  modified = File.mtime(ACCESS_LIST) # modified date/time
  if modified > last_modified
    true
  else
    false
  end
end

def access_allowed_beeps
x = PCProxLib.BeepNow(1, true)
end  

def access_denied_beeps
x = PCProxLib.BeepNow(3, false)
end  

# Stuff to read card
# number_keys = (0..9).map{ |i| "KEY_#{i}".to_sym }
# number_handler = keyboard.on(*number_keys) do |state, key|
#   next unless state == 0 # released
#   uid = 10*uid + key[4].to_i
# end

# enter_handler = keyboard.on(:KEY_ENTER) do |state|
#   next unless state == 0 # released
#   read_input = false
# end

def get_card(reader)
  @log.debug "Flushing #{reader} input..."
  reader.flush_input
  card = reader.readline("\r").chomp!
  @log.debug "Card read: #{card}"
  puts "Card read: #{card}"
  return card
end

def access_granted(reader, card, direction)
  @log.debug "Access granted: #{card}"
  puts "ACCESS GRANTED"
  
  # control relays for solenoid
  # calls external script so this script keeps on moving
  # external python script even, because fuck managing GPIO ports with ruby

  if direction == "in"
    @log.debug "firing ingress relay..."
    in_action = fork { exec("python3 /home/ubuntu/site-sentinel-box-usb-readers/solenoid_ingress.py") }
    Process.detach(in_action)
  elsif direction == "out"
    @log.debug "firing egress relay..."
    out_action = fork { exec("python3 /home/ubuntu/site-sentinel-box-usb-readers/solenoid_egress.py") }  
    Process.detach(out_action)
  end

  reader.write("rfid:out.led=2\n")
  reader.write("rfid:beep.now=101\n")
  sleep(1)
  reader.write("rfid:out.led=1\n")
  sleep(0.1) # need time for the reader buffer to clear or chaos ensues
end

def access_denied(reader, card)
  @log.warn "Access denied: #{card}"
  puts "ACCESS DENIED"
  reader.write("rfid:beep.now=3\n")
  sleep(0.1) # need time for the reader buffer to clear or chaos ensues
end

def log_access_granted(contractor_id, card, direction)
  AccessGrantedWorker.perform_async(contractor_id, card, direction, Time.now, GATE_ID)
end

def log_access_denied(card, direction)
  AccessDeniedWorker.perform_async(card, direction, Time.now, GATE_ID)
end

def verify_card_access(reader, card, access_list, direction)
  puts "VERIFYING..."
  @log.debug "Verifying card access: #{card}"
  encrypted_card = BCrypt::Engine.hash_secret(card, SALT)
  puts "Card: #{encrypted_card}"
  @log.debug "Encrypted card: #{encrypted_card}"
  
  contractor = access_list.find { |h| h['token'] == encrypted_card }
  if not contractor.nil?
    access_granted(reader, encrypted_card, direction)
    log_access_granted(contractor["contractor_id"], card, direction)    
  else
    access_denied(reader, encrypted_card)
    log_access_denied(card, direction)    
  end
end

def reader_online(reader, direction)
  @log.debug "Two beeps to show we're online! (#{direction} reader (#{reader}))"
  sleep 1.5 if direction == "egress" # so 'reader online' beeps happen separately, otherwise they happen at the same time
  reader.write("rfid:beep.now=2\n")
  sleep(1) # need time for the reader buffer to clear or chaos ensues
  reader.flush_input  
  sleep(1) # need time for the reader buffer to clear or chaos ensues
end  
