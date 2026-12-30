require "base64"
require "digest"
require "json"
require "net/http"
require "openssl"
require "time"
require "uri"

def encoded(value)
  Base64.urlsafe_encode64(value, padding: false)
end

def app_store_token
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

def get_document(path, token)
  uri = URI("https://api.appstoreconnect.apple.com#{path}")
  request = Net::HTTP::Get.new(uri)
  request["Authorization"] = "Bearer #{token}"
  response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: 15, read_timeout: 30) do |http|
    http.request(request)
  end
  raise "App Store Connect API returned HTTP #{response.code} for #{uri.path}" unless response.code.to_i == 200

  JSON.parse(response.body)
end

def query(path, parameters)
  "#{path}?#{URI.encode_www_form(parameters)}"
end

def latest_submission(submissions, platform)
  submissions
    .select { |item| item.dig("attributes", "platform") == platform }
    .select { |item| item.dig("attributes", "submittedDate") }
    .max_by { |item| Time.parse(item.dig("attributes", "submittedDate")) }
end

def version_for_submission(submission_id, token)
  document = get_document(
    query("/v1/reviewSubmissions/#{submission_id}/items", { "include" => "appStoreVersion", "limit" => 200 }),
    token
  )
  version = document.fetch("included", []).find { |item| item.fetch("type") == "appStoreVersions" }
  raise "Review submission #{submission_id} has no App Store version" unless version

  version
end

def version_with_build(version_id, token)
  get_document("/v1/appStoreVersions/#{version_id}?include=build", token)
end

def platform_row(platform, submission, token)
  return {
    platform: platform,
    version: "—",
    build: "—",
    submission_state: "MISSING",
    version_state: "MISSING",
    submitted_date: nil
  } unless submission

  related_version = version_for_submission(submission.fetch("id"), token)
  version_document = version_with_build(related_version.fetch("id"), token)
  version = version_document.fetch("data")
  build_id = version.dig("relationships", "build", "data", "id")
  included = version_document.fetch("included", []).to_h { |item| [item.fetch("id"), item] }
  build = included[build_id]

  {
    platform: platform,
    version: version.dig("attributes", "versionString") || "—",
    build: build&.dig("attributes", "version") || "—",
    submission_state: submission.dig("attributes", "state") || "UNKNOWN",
    version_state: version.dig("attributes", "appStoreState") || "UNKNOWN",
    submitted_date: submission.dig("attributes", "submittedDate")
  }
end

def category(rows)
  failure_states = %w[UNRESOLVED_ISSUES REJECTED METADATA_REJECTED INVALID_BINARY]
  completed_states = %w[
    READY_FOR_SALE PENDING_DEVELOPER_RELEASE PROCESSING_FOR_DISTRIBUTION
    PENDING_APPLE_RELEASE PREORDER_READY_FOR_SALE
  ]
  return "attention" if rows.any? { |row| failure_states.include?(row[:submission_state]) || failure_states.include?(row[:version_state]) }
  return "attention" if rows.any? { |row| row[:submission_state] == "MISSING" || row[:version_state] == "MISSING" }
  return "complete" if rows.all? { |row| completed_states.include?(row[:version_state]) }

  "waiting"
end

def report(rows, current_category)
  lines = [
    "## Proactiview App Review status",
    "",
    "| Platform | Version | Build | Submission | App Store version | Submitted |",
    "| --- | --- | --- | --- | --- | --- |"
  ]
  rows.each do |row|
    submitted = row[:submitted_date] ? Time.parse(row[:submitted_date]).utc.strftime("%Y-%m-%d %H:%M UTC") : "—"
    lines << "| #{row[:platform]} | #{row[:version]} | #{row[:build]} | `#{row[:submission_state]}` | `#{row[:version_state]}` | #{submitted} |"
  end
  lines.concat([
    "",
    "Overall state: **#{current_category}**.",
    "",
    "This monitor is read-only. It never submits, cancels, or edits an App Store version."
  ])
  lines.join("\n")
end

token = app_store_token
app_id = ENV.fetch("APP_STORE_CONNECT_APP_ID")
submissions = get_document(
  query("/v1/reviewSubmissions", { "filter[app]" => app_id, "limit" => 200 }),
  token
).fetch("data")

rows = %w[IOS MAC_OS].map do |platform|
  platform_row(platform, latest_submission(submissions, platform), token)
end
current_category = category(rows)
canonical = JSON.generate(rows.map { |row| row.sort.to_h })
fingerprint = Digest::SHA256.hexdigest(canonical)
report_path = ENV.fetch("APP_REVIEW_REPORT_PATH")
json_path = ENV.fetch("APP_REVIEW_JSON_PATH")
File.write(report_path, report(rows, current_category) + "\n")
File.write(json_path, JSON.pretty_generate({ category: current_category, fingerprint: fingerprint, platforms: rows }) + "\n")

if ENV["GITHUB_OUTPUT"]
  File.open(ENV.fetch("GITHUB_OUTPUT"), "a") do |file|
    file.puts("category=#{current_category}")
    file.puts("fingerprint=#{fingerprint}")
  end
end

puts "App Review status checked for iOS and macOS: #{current_category}."
