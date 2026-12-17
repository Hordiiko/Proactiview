require "base64"
require "json"
require "net/http"
require "openssl"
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
  digest = OpenSSL::Digest::SHA256.digest(unsigned)
  sequence = OpenSSL::ASN1.decode(key.dsa_sign_asn1(digest)).value
  signature = sequence.map { |integer| integer.value.to_s(16).rjust(64, "0") }.join
  "#{unsigned}.#{encoded([signature].pack("H*"))}"
end

def request(method, path, body = nil)
  uri = URI("https://api.appstoreconnect.apple.com#{path}")
  http_request = case method
                 when :get then Net::HTTP::Get.new(uri)
                 when :post then Net::HTTP::Post.new(uri)
                 when :patch then Net::HTTP::Patch.new(uri)
                 else raise "Unsupported HTTP method"
                 end
  http_request["Authorization"] = "Bearer #{api_token}"
  if body
    http_request["Content-Type"] = "application/json"
    http_request.body = JSON.generate(body)
  end
  response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(http_request) }
  return response if response.code.to_i.between?(200, 299)

  raise "App Store Connect API #{response.code}: #{response.body}"
end

app_id = ENV.fetch("APP_STORE_CONNECT_APP_ID")
build_number = ENV.fetch("BUILD_NUMBER")
group_names = ENV.fetch("TESTFLIGHT_GROUP_NAMES").split(",").map(&:strip)
builds = []

75.times do
  query = URI.encode_www_form(
    "filter[app]" => app_id,
    "filter[version]" => build_number,
    "include" => "preReleaseVersion",
    "limit" => "20"
  )
  document = JSON.parse(request(:get, "/v1/builds?#{query}").body)
  included = document.fetch("included", []).to_h { |item| [item.fetch("id"), item] }
  builds = document.fetch("data", []).map do |build|
    prerelease_id = build.dig("relationships", "preReleaseVersion", "data", "id")
    platform = included.dig(prerelease_id, "attributes", "platform")
    [build, platform]
  end
  failed = builds.select { |build, _| build.dig("attributes", "processingState") == "FAILED" }
  raise "Apple rejected build processing" unless failed.empty?

  valid_platforms = builds.select { |build, _| build.dig("attributes", "processingState") == "VALID" }.map(&:last)
  break if ["IOS", "MAC_OS"].all? { |platform| valid_platforms.include?(platform) }

  sleep 20
end

valid_build_pairs = builds.select { |build, _| build.dig("attributes", "processingState") == "VALID" }
valid_builds = valid_build_pairs.map(&:first)
platform_by_build_id = valid_build_pairs.to_h { |build, platform| [build.fetch("id"), platform] }
raise "Timed out waiting for iOS and macOS build processing" unless valid_builds.length >= 2

release_notes_path = ENV["RELEASE_NOTES_PATH"]
if release_notes_path && File.file?(release_notes_path)
  release_notes = File.read(release_notes_path, encoding: "UTF-8").strip[0, 4000]
  unless release_notes.empty?
    valid_builds.each do |build|
      build_id = build.fetch("id")
      localizations = JSON.parse(request(:get, "/v1/builds/#{build_id}/betaBuildLocalizations?limit=200").body).fetch("data")
      localization = localizations.find { |item| item.dig("attributes", "locale") == "pl" }

      if localization
        localization_id = localization.fetch("id")
        request(:patch, "/v1/betaBuildLocalizations/#{localization_id}", {
          data: {
            type: "betaBuildLocalizations",
            id: localization_id,
            attributes: { whatsNew: release_notes }
          }
        })
      else
        request(:post, "/v1/betaBuildLocalizations", {
          data: {
            type: "betaBuildLocalizations",
            attributes: { locale: "pl", whatsNew: release_notes },
            relationships: { build: { data: { type: "builds", id: build_id } } }
          }
        })
      end
    end
  end
end

groups = JSON.parse(request(:get, "/v1/apps/#{app_id}/betaGroups?limit=200").body).fetch("data")
selected_groups = groups.select { |group| group_names.include?(group.dig("attributes", "name")) }
missing_groups = group_names - selected_groups.map { |group| group.dig("attributes", "name") }
raise "Missing TestFlight groups: #{missing_groups.join(", ")}" unless missing_groups.empty?

assigned = []
skipped = []
selected_groups.each do |group|
  group_id = group.fetch("id")
  group_name = group.dig("attributes", "name")
  existing = JSON.parse(request(:get, "/v1/betaGroups/#{group_id}/builds?limit=200").body)
  existing_ids = existing.fetch("data").map { |build| build.fetch("id") }
  valid_builds.each do |build|
    build_id = build.fetch("id")
    platform = platform_by_build_id.fetch(build_id, "UNKNOWN")
    next if existing_ids.include?(build_id)

    begin
      request(:post, "/v1/betaGroups/#{group_id}/relationships/builds", {
        data: [{ type: "builds", id: build_id }]
      })
      assigned << "#{group_name}:#{platform}"
    rescue RuntimeError => error
      raise unless error.message.include?("App Store Connect API 404")

      skipped << "#{group_name}:#{platform}"
      warn "Apple did not expose build #{build_number} (#{platform}) to group #{group_name}; skipping this incompatible relationship"
      diagnostic_attributes = build.fetch("attributes", {}).slice(
        "expired", "processingState", "uploadedDate", "usesNonExemptEncryption", "version"
      )
      warn "Build diagnostics: #{JSON.generate(diagnostic_attributes)}; internal group: #{group.dig("attributes", "isInternalGroup")}"
    end
  end
end

platforms = builds.map(&:last).compact.sort.join(", ")
puts "Assigned build #{build_number} (#{platforms}) to: #{group_names.join(", ")}"
puts "New relationships: #{assigned.join(", ")}" unless assigned.empty?
puts "Skipped unavailable relationships: #{skipped.join(", ")}" unless skipped.empty?
