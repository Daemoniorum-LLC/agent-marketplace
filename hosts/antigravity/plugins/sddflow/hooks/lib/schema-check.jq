# schema-check.jq (spec 3.9): validates one value against a record schema written in the keyword subset of 3.9:
# type, required, properties, additionalProperties, enum, pattern, minLength, items, minItems.
#   jq -n --argjson schema "$S" --argjson value "$V" -f schema-check.jq
# prints {"ok": true|false, "errors": [{"path": ".a.b[0]", "why": "missing|type|enum|pattern|minLength|minItems|additional"}]}
# and exits 0 either way; the caller reads ok. A keyword outside the subset is never ignored: the schema is checked
# first, and any such keyword gives ok false with why "unsupported-keyword" and path the keyword's place in the schema;
# the value is not checked against a schema that has one. The same holds for a keyword whose value has the wrong shape
# and for a schema that is not an object, so every parsed schema gives one result object, never a jq error.
# Two limits of the subset: a boolean subschema (true/false in place of a schema) is outside it and reported as
# unsupported-keyword; the shipped schemas use none. pattern is matched with jq's regex engine, not JSON Schema's, so
# schema.test.sh holds every shipped pattern to the characters ^ $ [ ] { } , - 0-9 a-z A-Z, where the two agree.

def keywords: ["type", "required", "properties", "additionalProperties", "enum", "pattern", "minLength", "items", "minItems"];

# shape_ok($k): whether the value at . is a well-formed value for keyword $k.
def typenames: ["null", "boolean", "object", "array", "number", "integer", "string"];
def count_ok: type == "number" and . == floor and . >= 0;
def shape_ok($k):
  if $k == "type" then (type == "string" and IN(typenames[]))
                       or (type == "array" and length > 0 and all(.[]; type == "string" and IN(typenames[])))
  elif $k == "required" then type == "array" and all(.[]; type == "string")
  elif $k == "properties" or $k == "items" then type == "object"
  elif $k == "additionalProperties" then type == "object" or type == "boolean"
  elif $k == "enum" then type == "array"
  elif $k == "pattern" then type == "string"
  elif $k == "minLength" or $k == "minItems" then count_ok
  else false end;

# unsupported($p): the errors for the schema at ., $p being its path in the schema: a keyword outside the subset, a
# keyword whose value has the wrong shape, or a schema that is not an object. Nested schemas are walked only when
# their keyword is well-formed, so every schema value gives errors and never a jq error.
def unsupported($p):
  if type != "object" then {path: (if $p == "" then "." else $p end), why: "unsupported-keyword"}
  else . as $s
    | (keys[] as $k | select(($k | IN(keywords[]) | not) or ($s[$k] | shape_ok($k) | not))
       | {path: "\($p).\($k)", why: "unsupported-keyword"}),
      (if ($s.properties | type) == "object" then $s.properties | to_entries[] | .key as $k | .value | unsupported("\($p).properties.\($k)") else empty end),
      (if ($s.items | type) == "object" then $s.items | unsupported("\($p).items") else empty end),
      (if ($s.additionalProperties | type) == "object" then $s.additionalProperties | unsupported("\($p).additionalProperties") else empty end)
  end;

# types_of: the schema type names the value at . has; an integral number is both "number" and "integer".
def types_of: if type == "number" and . == floor then ["number", "integer"] else [type] end;

# check($s; $p): the errors for the value at . against schema $s, $p being the value's path. A wrong type stops the
# checks below it, so one mistake gives one error.
def check($s; $p):
  . as $x
  | if ($s | has("type")) and (($s.type | if type == "array" then . else [.] end) as $ts | $x | types_of | any(.[]; IN($ts[])) | not)
    then {path: $p, why: "type"}
    else
      (if ($s | has("enum")) and (any($s.enum[]; . == $x) | not) then {path: $p, why: "enum"} else empty end),
      (if ($x | type) == "string" then
         (if ($s | has("pattern")) and ((try ($x | test($s.pattern)) catch false) | not) then {path: $p, why: "pattern"} else empty end),
         (if ($s | has("minLength")) and ($x | length) < $s.minLength then {path: $p, why: "minLength"} else empty end)
       else empty end),
      (if ($x | type) == "array" then
         (if ($s | has("minItems")) and ($x | length) < $s.minItems then {path: $p, why: "minItems"} else empty end),
         (if ($s | has("items")) then range(0; $x | length) as $i | $x[$i] | check($s.items; "\($p)[\($i)]") else empty end)
       else empty end),
      (if ($x | type) == "object" then
         (($s.required // [])[] | select(. as $r | $x | has($r) | not) | {path: "\($p).\(.)", why: "missing"}),
         ($x | to_entries[] | .key as $k | .value
          | if ($s.properties // {}) | has($k) then check($s.properties[$k]; "\($p).\($k)")
            elif $s.additionalProperties == false then {path: "\($p).\($k)", why: "additional"}
            elif ($s.additionalProperties | type) == "object" then check($s.additionalProperties; "\($p).\($k)")
            else empty end)
       else empty end)
    end;

# The root's path is ""; shown as ".", and an index at the root as ".[0]".
def shown: if . == "" then "." elif startswith("[") then "." + . else . end;

[$schema | unsupported("")] as $u
| (if ($u | length) > 0 then $u else [$value | check($schema; "")] end) as $e
| {ok: ($e | length == 0), errors: ($e | map(.path |= shown))}
