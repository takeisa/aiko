# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Aiko
  module LLM
    class OpenAICompatible < Client
      OPEN_TIMEOUT = 10
      READ_TIMEOUT = 300
      RETRY_WAITS = [1, 4].freeze

      def initialize(api_key:, base_url:, model:, sleeper: ->(sec) { sleep(sec) })
        super()
        @api_key = api_key
        @endpoint = URI.parse("#{base_url.sub(%r{/+\z}, "")}/chat/completions")
        @model = model
        @sleeper = sleeper
      end

      def chat(messages:, tools: [])
        body = { "model" => @model, "messages" => messages }
        body["tools"] = tools unless tools.empty?

        status, response_body = post_with_retry(body)
        unless (200..299).cover?(status)
          raise APIError, "API request failed with status #{status}: #{response_body.to_s[0, 500]}"
        end

        to_response(parse_json(response_body))
      end

      private

      def post_with_retry(body)
        status, response_body = post_json(body)
        RETRY_WAITS.each do |wait|
          break unless status == 429 || (500..599).cover?(status)

          @sleeper.call(wait)
          status, response_body = post_json(body)
        end
        [status, response_body]
      end

      # テストではこのメソッドをオーバーライドしてHTTPをスタブする
      def post_json(body)
        http = Net::HTTP.new(@endpoint.host, @endpoint.port)
        http.use_ssl = @endpoint.scheme == "https"
        http.open_timeout = OPEN_TIMEOUT
        http.read_timeout = READ_TIMEOUT

        request = Net::HTTP::Post.new(@endpoint.request_uri)
        request["Authorization"] = "Bearer #{@api_key}"
        request["Content-Type"] = "application/json"
        request.body = JSON.generate(body)

        response = http.request(request)
        [response.code.to_i, response.body]
      rescue Net::OpenTimeout, Net::ReadTimeout, SystemCallError, OpenSSL::SSL::SSLError => e
        raise APIError, "API request failed: #{e.class}: #{e.message}"
      end

      def parse_json(body)
        JSON.parse(body)
      rescue JSON::ParserError => e
        raise APIError, "invalid JSON response: #{e.message}"
      end

      def to_response(json)
        message = json.dig("choices", 0, "message")
        raise APIError, "response has no choices: #{json.inspect[0, 500]}" unless message

        Response.new(
          content: message["content"],
          tool_calls: (message["tool_calls"] || []).map { |tc| to_tool_call(tc) },
          raw_message: message,
          usage: json["usage"] || {}
        )
      end

      def to_tool_call(tool_call)
        function = tool_call.fetch("function", {})
        arguments = JSON.parse(function["arguments"].to_s)
        arguments = {} unless arguments.is_a?(Hash)
        ToolCall.new(id: tool_call["id"], name: function["name"], arguments: arguments)
      rescue JSON::ParserError => e
        ToolCall.new(id: tool_call["id"], name: function["name"], arguments: {},
                     parse_error: e.message)
      end
    end
  end
end
