require "llamero"

# The schema our LLM output must conform to.
#
# Subclass Llamero::BaseGrammar and declare plain Crystal properties.
# Three rules:
#   1. Defaults control missing-key behavior at the parse gate: a property
#      WITHOUT a default fails the parse if the model omits it (that's
#      what we want here — a hard gate); a property WITH a default is
#      silently filled in when the model omits it. Leave defaults off
#      unless you really want that lenient behavior.
#   2. Non-nilable types become `required` in the generated JSON Schema
#      (with or without a default); nilable types (String?) become
#      optional/nullable.
#   3. You never construct these by hand — instances only come out of the
#      parse. A plain `ReviewVerdict.new` fails to compile with "wrong
#      number of arguments (given 0, expected 1)" because the JSON pull
#      parser is the only constructor (define your own `initialize` if
#      you need manual construction).
#
# Supported property types: String, Int8..Int64/UInt8..UInt64,
# Float32/Float64, Bool, Time (date-time), Array(T), and nested
# BaseGrammar subclasses (emitted as $defs/$ref). Stick to this list:
# anything else falls back to "string" in the generated schema while
# Crystal still parses into the real type — a mismatch you don't want.
class ReviewVerdict < Llamero::BaseGrammar
  property sentiment : String
  property stars : Int32
  property would_recommend : Bool
end

# You can inspect the generated draft-07 JSON Schema at any time:
#
#   puts ReviewVerdict.to_json_schema_string
#
# It includes `additionalProperties: false` and a `required` list built
# from your non-nilable properties.

REVIEW_TEXT = <<-REVIEW
  I bought this kettle three weeks ago. It boils fast and looks great on
  the counter, but the lid hinge already feels loose and the handle gets
  hotter than I'd like. For the price I expected sturdier build quality.
  REVIEW
