require "./review_schema"

# Cloud track: structured JSON from OpenAI with automatic failover to
# Anthropic, Groq, and OpenRouter.
#
# Llamero::Client is abstract — you subclass it once, pick your provider
# order in the initializer, and the rest of your app never mentions
# providers again. API keys come from OPENAI_API_KEY, ANTHROPIC_API_KEY,
# GROQ_API_KEY, and OPENROUTER_API_KEY environment variables. Providers
# with no key are silently skipped at construction time; if NO provider
# has a key, .new raises Llamero::APIError immediately (not at call time).
class ReviewClient < Llamero::Client
  def initialize
    super(
      primary: :openai,
      fallbacks: [:anthropic, :groq, :openrouter],
      retry_config: Llamero::RetryConfig.new(
        max_retries: 3,
        initial_delay: 1.second
      )
    )

    # Optional: watch the failover machinery work.
    on_fallback do |from, to, error|
      STDERR.puts "failover #{from} -> #{to}: #{error.message}"
    end

    on_retry do |provider, attempt, error|
      STDERR.puts "retry ##{attempt} on #{provider}: #{error.message}"
    end
  end
end

messages = [
  Llamero::Message.system("You analyze product reviews."),
  Llamero::Message.user("Analyze this review:\n\n#{REVIEW_TEXT}"),
]

begin
  client = ReviewClient.new

  # chat_structured sends your schema to the provider's structured-output
  # API (strict server-side enforcement), then parses the reply with
  # ReviewVerdict.from_json. If a provider returns anything that doesn't
  # parse, llamero fails over to the next provider automatically.
  response = client.chat_structured(messages, ReviewVerdict)

  verdict = response.parsed.not_nil! # schema-valid or we never got here
  puts "provider used:   #{response.provider_used}"
  puts "attempts:        #{response.attempts}"
  puts "sentiment:       #{verdict.sentiment}"
  puts "stars:           #{verdict.stars}"
  puts "would recommend: #{verdict.would_recommend}"
rescue ex : Llamero::APIError
  # No keys configured, or "All N providers failed".
  STDERR.puts "cloud call failed: #{ex.message}"
  STDERR.puts "set OPENAI_API_KEY (or any fallback provider's key) and rerun"
  exit 1
end
