require 'net/http'
require 'json'

class HolidayService
  API_URL = 'https://holidays-jp.github.io/api/v1/date.json'.freeze
  OPEN_TIMEOUT = 3
  READ_TIMEOUT = 5
  FAILURE_CACHE_TTL = 5.minutes

  def self.holidays
    current_key = Time.current.strftime('%Y-%m')
    cache_key = "holidays-#{current_key}"

    cached_data = Rails.cache.read(cache_key)
    return cached_data if cached_data

    data = fetch_holidays
    expires_in = data.empty? ? FAILURE_CACHE_TTL : 1.month
    Rails.cache.write(cache_key, data, expires_in: expires_in)
    data
  end

  def self.fetch_holidays
    uri = URI(API_URL)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_NONE # Workaround for SSL certificate issues in some environments
    http.open_timeout = OPEN_TIMEOUT
    http.read_timeout = READ_TIMEOUT
    http.write_timeout = READ_TIMEOUT
    http.max_retries = 0

    response = http.get(uri.path)
    data = JSON.parse(response.body)

    if data.empty?
      Rails.logger.warn('Fetched holidays are empty.')
      return {}
    end

    data
  rescue StandardError => e
    Rails.logger.error("Failed to fetch holidays: #{e.message}")
    {}
  end
end
