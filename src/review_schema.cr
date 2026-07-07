require "llamero"

# The schema our LLM output must conform to.
#
# Subclass Llamero::BaseGrammar and declare plain Crystal properties.
# Two rules:
#   1. EVERY property needs a default value. Without defaults the class's
#      only constructor is the JSON pull parser, so a plain `.new` fails
#      to compile with "wrong number of arguments (given 0, expected 1)".
#   2. Non-nilable types become `required` in the generated JSON Schema;
#      nilable types (String?) become optional/nullable.
#
# Supported property types: String, Int8..Int64/UInt8..UInt64,
# Float32/Float64, Bool, Time (date-time), Array(T), and nested
# BaseGrammar subclasses (emitted as $defs/$ref).
class ReviewVerdict < Llamero::BaseGrammar
  property sentiment : String = ""
  property stars : Int32 = 0
  property would_recommend : Bool = false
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
