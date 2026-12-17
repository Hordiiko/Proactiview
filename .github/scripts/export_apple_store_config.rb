require "base64"
require "json"
require "net/http"
require "openssl"
require "time"
require "uri"

def encoded(value)
  Base64.urlsafe_encode64(value, padding: false)
end

def api_token
  key_id = ENV.fetch("APP_STORE_CONNECT_KEY_ID")
  issuer_id = ENV.fetch("APP_STORE_CONNECT_ISSUER_ID")
  key = OpenSSL::PKey::EC.new(File.read(ENV.fetch("APP_STORE_CONNECT_KEY_PATH")))
  now = Time.now.to_i
  header = encoded(JSON.generate({ alg: "ES256", kid: key_id, typ: "JWT" }))
  payload = encoded(JSON.generate({ iss: issuer_id, iat: now, exp: now + 600, aud: "appstoreconnect-v1" }))
  unsigned = "#{header}.#{payload}"
  sequence = OpenSSL::ASN1.decode(key.dsa_sign_asn1(OpenSSL::Digest::SHA256.digest(unsigned))).value
  signature = sequence.map { |integer| integer.value.to_s(16).rjust(64, "0") }.join
  "#{unsigned}.#{encoded([signature].pack("H*"))}"
end

def document(path)
  uri = URI(path.start_with?("https://") ? path : "https://api.appstoreconnect.apple.com#{path}")
  request = Net::HTTP::Get.new(uri)
  request["Authorization"] = "Bearer #{api_token}"
  response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(request) }
  raise "App Store Connect API #{response.code}: #{response.body}" unless response.code.to_i.between?(200, 299)

  JSON.parse(response.body)
end

def all_data(path)
  data = []
  next_path = path
  while next_path
    page = document(next_path)
    data.concat(page.fetch("data"))
    next_path = page.dig("links", "next")
  end
  data
end

app_id = ENV.fetch("APP_STORE_CONNECT_APP_ID")
app = document("/v1/apps/#{app_id}").fetch("data")
groups = all_data("/v1/apps/#{app_id}/betaGroups?limit=200")

group_records = groups.map do |group|
  group_id = group.fetch("id")
  testers = all_data("/v1/betaGroups/#{group_id}/betaTesters?limit=200")
  {
    id: group_id,
    name: group.dig("attributes", "name"),
    public_link_enabled: group.dig("attributes", "isPublicLinkEnabled"),
    public_link_limit: group.dig("attributes", "publicLinkLimit"),
    testers: testers.map do |tester|
      {
        id: tester.fetch("id"),
        email: tester.dig("attributes", "email"),
        first_name: tester.dig("attributes", "firstName"),
        last_name: tester.dig("attributes", "lastName")
      }
    end
  }
end

result = {
  generated_at: Time.now.utc.iso8601,
  application: {
    id: app.fetch("id"),
    name: app.dig("attributes", "name"),
    bundle_id: app.dig("attributes", "bundleId"),
    sku: app.dig("attributes", "sku")
  },
  beta_groups: group_records
}

File.write(ENV.fetch("BACKUP_OUTPUT_PATH"), JSON.pretty_generate(result) + "\n")
puts "Exported #{group_records.length} TestFlight groups and #{group_records.sum { |group| group.fetch(:testers).length }} tester memberships."
