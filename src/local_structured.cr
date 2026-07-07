require "./review_schema"

# Local track: structured JSON from an MLX model running on Apple
# Silicon — no Python, no llama.cpp, no GGUF files. The model is a
# HuggingFace mlx-community safetensors repo, auto-downloaded to
# ~/.llamero/models on first load_model.
runtime = Llamero::Native::MLXRuntime.new(
  model_id: "mlx-community/gemma-3-1b-it-4bit"
)

# CRITICAL GATE: without the built Swift bridge, llamero silently falls
# back to a deterministic MockBridge whose reply is the literal string
# "mock response from <model_id>" — which is not JSON, so chat_structured
# raises StructuredParseError and it looks like the library is broken.
unless runtime.real_bridge?
  STDERR.puts "No real MLX bridge found (running on #{runtime.bridge_name})."
  STDERR.puts "Build it once: cd lib/llamero/native/llamero-mlx && ./build.sh"
  exit 1
end

session = runtime.start_session
load_metrics = session.load_model # mandatory before chat — skipping it raises SessionStateError
puts "model loaded in #{load_metrics.load_time_ms.round}ms"

# NOTE: no Message.system here. On the native track chat_structured
# prepends its own schema system message, and gemma's chat template
# rejects a second one with: GenerationError "Conversation roles must
# alternate user/assistant/user/assistant/...". Put persona text in the
# user message instead.
messages = [
  Llamero::Message.user("You analyze product reviews. Analyze this review:\n\n#{REVIEW_TEXT}"),
]

# Local models aren't schema-constrained server-side; llamero injects the
# schema into the prompt, strips code fences from the reply, and parses
# with ReviewVerdict.from_json. Small models occasionally emit JSON that
# doesn't conform, so wrap the call in a short retry loop. Retries are
# cheap: the model stays resident in memory between attempts.
verdict = nil
3.times do |attempt|
  begin
    response = session.chat_structured(messages, ReviewVerdict, max_tokens: 200)
    verdict = response.parsed
    puts "#{response.metrics.output_tokens} tokens @ #{response.metrics.tokens_per_second.round(1)} tok/s"
    break
  rescue ex : Llamero::Native::StructuredParseError
    STDERR.puts "attempt #{attempt + 1} produced malformed JSON:"
    STDERR.puts ex.raw_text # exactly what the model said — great for debugging
    # Optional: feed the failure back to the model before retrying.
    messages << Llamero::Message.assistant(ex.raw_text)
    messages << Llamero::Message.user("That was not valid JSON for the schema. Reply with ONLY a valid JSON object.")
  end
end

if verdict
  puts "sentiment:       #{verdict.sentiment}"
  puts "stars:           #{verdict.stars}"
  puts "would recommend: #{verdict.would_recommend}"
else
  STDERR.puts "no schema-valid JSON after 3 attempts"
  exit 1
end
