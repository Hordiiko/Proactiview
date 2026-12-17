require "base64"
require "json"
require "net/http"
require "openssl"
require "time"
require "uri"

def encoded(value)
  Base64.urlsafe_encode64(value, padding: false)
end

key_id = ENV.fetch("APP_STORE_CONNECT_KEY_ID")
issuer_id = ENV.fetch("APP_STORE_CONNECT_ISSUER_ID")
key = OpenSSL::PKey::EC.new(File.read(ENV.fetch("APP_STORE_CONNECT_KEY_PATH")))
now = Time.now.to_i
header = encoded(JSON.generate({ alg: "ES256", kid: key_id, typ: "JWT" }))
payload = encoded(JSON.generate({ iss: issuer_id, iat: now, exp: now + 600, aud: "appstoreconnect-v1" }))
unsigned = "#{header}.#{payload}"
sequence = OpenSSL::ASN1.decode(key.dsa_sign_asn1(OpenSSL::Digest::SHA256.digest(unsigned))).value
signature = sequence.map { |integer| integer.value.to_s(16).rjust(64, "0") }.join
token = "#{unsigned}.#{encoded([signature].pack("H*"))}"

def get_document(path, token)
  uri = URI("https://api.appstoreconnect.apple.com#{path}")
  request = Net::HTTP::Get.new(uri)
  request["Authorization"] = "Bearer #{token}"
  response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(request) }
  raise "App Store Connect API #{response.code}: #{response.body}" unless response.code.to_i == 200

  JSON.parse(response.body)
end

app_id = ENV.fetch("APP_STORE_CONNECT_APP_ID")
apps = get_document("/v1/apps?filter[id]=#{app_id}&limit=1", token).fetch("data")
raise "Proactiview is not accessible with this App Store Connect key" if apps.empty?

certificates = get_document("/v1/certificates?limit=200", token).fetch("data")
distribution = certificates.select { |item| item.dig("attributes", "certificateType") == "DISTRIBUTION" }
raise "No Apple Distribution certificate is available" if distribution.empty?

expiration = distribution.map { |item| Time.parse(item.dig("attributes", "expirationDate")) }.max
days = ((expiration - Time.now) / 86_400).floor
if ENV["GITHUB_OUTPUT"]
  File.open(ENV.fetch("GITHUB_OUTPUT"), "a") { |file| file.puts("certificate_days=#{days}") }
end

puts "App Store Connect access is valid. Apple Distribution certificate expires in #{days} days."
