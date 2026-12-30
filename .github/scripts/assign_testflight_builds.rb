# encoding: UTF-8

require "base64"
require "digest"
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

def request_with_404_retry(method, path, body = nil, attempts: 30, delay: 20)
  attempts.times do |attempt|
    begin
      return request(method, path, body)
    rescue RuntimeError => error
      raise unless error.message.include?("App Store Connect API 404")
      raise if attempt == attempts - 1

      warn "Apple has not propagated the TestFlight resource yet; retry #{attempt + 1}/#{attempts - 1} in #{delay} seconds"
      sleep delay
    end
  end
end

def beta_review_submission(build_id)
  response = request(:get, "/v1/builds/#{build_id}/betaAppReviewSubmission")
  JSON.parse(response.body)["data"]
rescue RuntimeError => error
  raise unless error.message.include?("App Store Connect API 404")

  nil
end

def enable_automatic_notifications(build_id)
  response = request_with_404_retry(:get, "/v1/builds/#{build_id}/buildBetaDetail")
  detail = JSON.parse(response.body).fetch("data")
  return if detail.dig("attributes", "autoNotifyEnabled") == true

  request(:patch, "/v1/buildBetaDetails/#{detail.fetch("id")}", {
    data: {
      type: "buildBetaDetails",
      id: detail.fetch("id"),
      attributes: { autoNotifyEnabled: true }
    }
  })
end

def submit_for_beta_review(build_id, build_number, platform)
  submission = beta_review_submission(build_id)
  state = submission&.dig("attributes", "betaReviewState")
  return if ["WAITING_FOR_REVIEW", "IN_REVIEW", "APPROVED"].include?(state)
  raise "Beta App Review rejected build #{build_number} (#{platform})" if state == "REJECTED"

  body = {
    data: {
      type: "betaAppReviewSubmissions",
      relationships: { build: { data: { type: "builds", id: build_id } } }
    }
  }
  request_with_404_retry(:post, "/v1/betaAppReviewSubmissions", body)
  puts "Submitted build #{build_number} (#{platform}) for Beta App Review"
rescue RuntimeError => error
  if error.message.include?("App Store Connect API 422") && error.message.include?("ANOTHER_BUILD_IN_REVIEW")
    puts "Deferred Beta App Review for build #{build_number} (#{platform}): another build in this train is still under review"
    return
  end

  raise unless error.message.include?("App Store Connect API 409")

  submission = beta_review_submission(build_id)
  raise unless submission

  puts "Beta App Review submission already exists for build #{build_number} (#{platform})"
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

def build_localizations(build_id)
  response = request_with_404_retry(:get, "/v1/builds/#{build_id}/betaBuildLocalizations?limit=200")
  JSON.parse(response.body).fetch("data").to_h { |item| [item.dig("attributes", "locale"), item] }
end

def sync_notes(build_id, platform, notes)
  current = build_localizations(build_id)
  notes.each do |locale, text|
    item = current[locale]
    next if item&.dig("attributes", "whatsNew") == text

    if item
      id = item.fetch("id")
      request(:patch, "/v1/betaBuildLocalizations/#{id}", {
        data: { type: "betaBuildLocalizations", id: id, attributes: { whatsNew: text } }
      })
    else
      request(:post, "/v1/betaBuildLocalizations", {
        data: {
          type: "betaBuildLocalizations",
          attributes: { locale: locale, whatsNew: text },
          relationships: { build: { data: { type: "builds", id: build_id } } }
        }
      })
    end
  end

  verified = build_localizations(build_id)
  notes.each do |locale, text|
    unless verified.dig(locale, "attributes", "whatsNew") == text
      raise "Opis w TestFlight różni się od pliku wydania dla #{platform}, #{locale}."
    end

    puts "Potwierdzono opis TestFlight dla #{platform}, #{locale} (#{text.length} znaków, SHA-256 #{Digest::SHA256.hexdigest(text)})."
  end
end

# Samo przypisywanie grup bez publikacji nie zmienia opisów starszych wersji.
if ENV["RELEASE_NOTES_PATH"] || ENV["RELEASE_NOTES_EN_PATH"]
  notes = { "pl" => ENV.fetch("RELEASE_NOTES_PATH"), "en-US" => ENV.fetch("RELEASE_NOTES_EN_PATH") }
  notes.transform_values! { |path| File.read(path, encoding: "UTF-8").strip }
  unless notes.values.uniq.size == 2 && notes.values.all? { |text| text.length.between?(1, 4000) }
    raise "Wydanie wymaga odrębnych opisów po polsku i angielsku, do 4000 znaków każdy."
  end

  valid_builds.each do |build|
    build_id = build.fetch("id")
    sync_notes(build_id, platform_by_build_id.fetch(build_id), notes)
  end
end

groups = JSON.parse(request(:get, "/v1/apps/#{app_id}/betaGroups?limit=200").body).fetch("data")
selected_groups = groups.select { |group| group_names.include?(group.dig("attributes", "name")) }
missing_groups = group_names - selected_groups.map { |group| group.dig("attributes", "name") }
raise "Missing TestFlight groups: #{missing_groups.join(", ")}" unless missing_groups.empty?

assigned = []
selected_groups.each do |group|
  group_id = group.fetch("id")
  group_name = group.dig("attributes", "name")
  existing = JSON.parse(request(:get, "/v1/betaGroups/#{group_id}/builds?limit=200").body)
  existing_ids = existing.fetch("data").map { |build| build.fetch("id") }
  valid_builds.each do |build|
    build_id = build.fetch("id")
    platform = platform_by_build_id.fetch(build_id, "UNKNOWN")
    next if existing_ids.include?(build_id)

    request_with_404_retry(:post, "/v1/betaGroups/#{group_id}/relationships/builds", {
      data: [{ type: "builds", id: build_id }]
    })
    assigned << "#{group_name}:#{platform}"
  end
end

selected_groups.each do |group|
  group_id = group.fetch("id")
  group_name = group.dig("attributes", "name")
  existing = JSON.parse(request(:get, "/v1/betaGroups/#{group_id}/builds?limit=200").body)
  existing_ids = existing.fetch("data").map { |build| build.fetch("id") }
  missing = valid_builds.reject { |build| existing_ids.include?(build.fetch("id")) }
  next if missing.empty?

  missing_platforms = missing.map { |build| platform_by_build_id.fetch(build.fetch("id"), "UNKNOWN") }
  raise "TestFlight group #{group_name} is missing build #{build_number}: #{missing_platforms.join(", ")}"
end

if selected_groups.any? { |group| group.dig("attributes", "isInternalGroup") == false }
  valid_builds.each do |build|
    build_id = build.fetch("id")
    platform = platform_by_build_id.fetch(build_id, "UNKNOWN")
    enable_automatic_notifications(build_id)
    submit_for_beta_review(build_id, build_number, platform)
  end
end

platforms = builds.map(&:last).compact.sort.join(", ")
puts "Assigned build #{build_number} (#{platforms}) to: #{group_names.join(", ")}"
puts "New relationships: #{assigned.join(", ")}" unless assigned.empty?
