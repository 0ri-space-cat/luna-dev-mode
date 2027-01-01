extends SceneTree
## Validate the actual Godot shader-language uniform parser and identical
## source defaults against six pre-refactor 8e63254 shaders, plus the
## explicitly approved zero-default hack parameters. Not GPU QA.
func expand(code: String)->String:
 var include_regex:=RegEx.new()
 include_regex.compile('(?m)^#include "([^"]+)"$')
 for m in include_regex.search_all(code):
  var path:=m.get_string(1)
  assert(path.begins_with("res://rendering/") and FileAccess.file_exists(path))
  code=code.replace(m.get_string(0),FileAccess.get_file_as_string(path))
 return code
func declarations(code: String)->Array[String]:
 var re:=RegEx.new()
 re.compile("(?m)^\\s*uniform\\s+([^;]+);")
 var whitespace:=RegEx.new()
 whitespace.compile("\\s+")
 var parts:Array[String]=[]
 for m in re.search_all(expand(code)):
  parts.append(whitespace.sub(m.get_string(1),"",true))
 parts.sort()
 return parts
func _initialize():
 var baseline: Variant=JSON.parse_string(FileAccess.get_file_as_string("res://qa/toon_uniform_baseline.json"))
 assert(baseline is Dictionary and baseline.size()==6)
 for p in baseline:
  var material_shader: Shader=load("res://"+str(p))
  assert(material_shader!=null,p)
  var fields: Dictionary=baseline[p].parser_fields.duplicate(true)
  var expected_declarations:Array=Array(baseline[p].declarations)
  # The target-only outline and the new local wash never alter the base
  # shader at zero. Authorize precisely these added uniforms; all earlier
  # defaults, material masks and portal declarations must match byte-for-byte.
  var effect_field:Dictionary={"hint":1,"hint_string":"0.0,1.0,0.0010000000475","type":3}
  fields["wand_glitch_wash"]=effect_field
  expected_declarations.append("floatwand_glitch_wash:hint_range(0.0,1.0)=0.0")
  if str(p) in ["fox/paint.gdshader","fox/line.gdshader"]:
   fields["rain_inking"]={"hint":0,"hint_string":"","type":1}
   fields["rain_ink"]={"hint":0,"hint_string":"","type":20}
   fields["rain_rows"]={"hint":0,"hint_string":"","type":5}
   fields["rain_edge"]={"hint":0,"hint_string":"","type":3}
   expected_declarations.append_array(["boolrain_inking=false","vec4rain_ink:source_color=vec4(1.,.44,.76,1.)","vec2rain_rows=vec2(1.1,1.1)","floatrain_edge=.003"])
  expected_declarations.sort()
  var parsed:=material_shader.get_shader_uniform_list()
  assert(parsed.size()==fields.size(),p+" uniform count")
  for item in parsed:
   assert(fields.has(String(item.name)),p+":"+str(item.name))
   var expected:Dictionary=fields[String(item.name)]
   assert(int(item.type)==int(expected.type) and int(item.hint)==int(expected.hint) and item.hint_string==expected.hint_string,p+":"+str(item.name))
  assert(declarations(material_shader.code)==expected_declarations,p+" source declaration/default mismatch")
  print("PARSED ",p," ",fields.size()," exact uniforms and source defaults")
 assert(FileAccess.get_sha256("res://rendering/portal_clip_3d.gdshaderinc")=="c7ff8ddb46c424cdc13610f59b78ce4e4a9175d0cb41d64688278c41aa0be3a1",
  "Shared portal clipping must be byte-identical to the former two copies")
 print("PASS six shader uniform/source-default contracts; portal clipping byte-identical; no GPU frame claimed")
 quit()
