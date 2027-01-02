extends RefCounted
## Pure validation/planning kernel for authored ability-token custody.
## A manifest is trusted authored data, never a save payload. Actual native
## Scanner/Stamp/Catalog authorities must authorize a move before calling plan.
## This does not seed a token, mutate a record, create a body or grant an ability.
const Components=preload("res://scripts/core/component_registry.gd")
const LIMIT:=64
const SLOTS:=4
const BANK:="BANK"
const STAMP:="STAMP"
const DESTROYED:="DESTROYED"
const LEGACY_REGEN:="MEADOWS_AXOLOTL_REGENERATION"

static func _id(value:Variant)->bool:
 return value is String and not value.is_empty() and value.length()<=96 and value.is_valid_identifier()
static func _ordinary_owner(value:Variant)->bool:
 return _id(value) and value not in [BANK,STAMP,DESTROYED,"LUNA"]
static func _descriptor(entry:Variant)->bool:
 if not entry is Dictionary or entry.size()!=3 or not _id(entry.get("ability_id")) or not entry.get("enabled") is bool or not entry.get("protected") is bool:return false
 return Components.validate("ABILITY_SET",{"ids":[],"instances":{"TEST_TOKEN":entry}}).ok
static func _valid_manifest(manifest:Dictionary)->bool:
 if manifest.is_empty() or manifest.size()>LIMIT:return false
 for token in manifest:
  var entry:Variant=manifest[token]
  if not _id(token) or not entry is Dictionary or entry.size()!=2 or not _ordinary_owner(entry.get("donor")) or not _descriptor(entry.get("module")):return false
 return true
static func known(manifest:Dictionary,token:String,module:Variant)->bool:
 var entry:Variant=manifest.get(token)
 return entry is Dictionary and entry.get("module")==module and _descriptor(module)
static func _container(manifest:Dictionary,stock:Variant,owner:String,seen:Dictionary,limit:int,unique_types:bool)->bool:
 if not stock is Dictionary or stock.size()>limit:return false
 var types:Dictionary={}
 for token in stock:
  if not _id(token) or seen.has(token) or not known(manifest,token,stock[token]):return false
  var ability:String=stock[token].ability_id
  if unique_types and types.has(ability):return false
  types[ability]=true;seen[token]=owner
 return true

# Pure logical projection of verified physical-record sets. Destroyed receipts
# are supplied only after the caller validates native death or portable proof.
# Their values are descriptors; actual tombstone evidence is separate.
static func partition(manifest:Dictionary,stock:Variant,stamp:Variant,hosts:Variant,destroyed:Variant)->Dictionary:
 if not _valid_manifest(manifest) or not hosts is Dictionary:return {}
 var seen:Dictionary={}
 if not _container(manifest,stock,BANK,seen,LIMIT,false) or not _container(manifest,stamp,STAMP,seen,1,true) or not _container(manifest,destroyed,DESTROYED,seen,LIMIT,false):return {}
 for owner in hosts:
  if not _ordinary_owner(owner) or not _container(manifest,hosts[owner],owner,seen,SLOTS,true):return {}
 if seen.size()!=manifest.size():return {}
 return seen

# Shared prospective transfer check, independent of how UI grants authority.
# A transaction returns new detached dictionaries, never mutates caller input.
# The runtime revalidates the live custody receipt before committing it.
static func _bucket(state:Dictionary,owner:String)->Dictionary:
 if owner==BANK:return state.stock
 if owner==STAMP:return state.stamp
 if owner==DESTROYED:return state.destroyed
 return state.hosts[owner]

static func plan_move(manifest:Dictionary,state:Dictionary,token:String,from:String,to:String)->Dictionary:
 if not state.has_all(["stock","stamp","hosts","destroyed"]) or state.size()!=4 or from==to or from==DESTROYED or to==DESTROYED or (from!=BANK and to!=BANK):return {}
 var owners:=partition(manifest,state.stock,state.stamp,state.hosts,state.destroyed)
 if owners.is_empty() or owners.get(token)!=from:return {}
 if to not in [BANK,STAMP] and not state.hosts.has(to):return {}
 var module:Dictionary=manifest[token].module
 if not module.enabled or module.protected:return {}
 var next:=state.duplicate(true)
 var source:=_bucket(next,from);var dest:=_bucket(next,to)
 source.erase(token);dest[token]=module.duplicate(true)
 var after:=partition(manifest,next.stock,next.stamp,next.hosts,next.destroyed)
 if after.is_empty() or after.get(token)!=to:return {}
 return {"before":owners,"after":after,"state":next,"receipt":fingerprint(state)}


# Catalog selection must be one atomic plan, not a series of independent
# checks against the initial body capacity.
static func plan_catalog_install(manifest:Dictionary,state:Dictionary,tokens:Array,owner:String)->Dictionary:
 if not _ordinary_owner(owner) or tokens.is_empty() or tokens.size()>SLOTS:return {}
 var initial:=state.duplicate(true);var before:Dictionary={};var after:Dictionary={}
 for token in tokens:
  if not token is String:return {}
  var step:=plan_move(manifest,initial,token,BANK,owner)
  if step.is_empty():return {}
  if before.is_empty():before=step.before
  initial=step.state;after=step.after
 return {"before":before,"after":after,"state":initial,"receipt":fingerprint(state)}

static func fingerprint(state:Dictionary)->String:return JSON.stringify(state,"",true,true).sha256_text()
static func still_current(state:Dictionary,plan:Dictionary)->bool:
 return plan.get("receipt","")==fingerprint(state) and plan.get("state") is Dictionary

# Emit a replacement partition for the already-authorized real destruction of
# one body, not for damage, escape, storage, copying, or merely missing rows.
static func plan_destroy(manifest:Dictionary,state:Dictionary,owner:String,validated_tokens:Dictionary)->Dictionary:
 if not state.has_all(["stock","stamp","hosts","destroyed"]) or state.size()!=4 or not _ordinary_owner(owner):return {}
 var previous:=partition(manifest,state.stock,state.stamp,state.hosts,state.destroyed)
 if previous.is_empty() or not state.hosts.has(owner) or state.hosts[owner].is_empty() or state.hosts[owner]!=validated_tokens:return {}
 var next:=state.duplicate(true)
 for token:String in validated_tokens:next.destroyed[token]=validated_tokens[token].duplicate(true)
 next.hosts.erase(owner)
 var after:=partition(manifest,next.stock,next.stamp,next.hosts,next.destroyed)
 if after.is_empty():return {}
 return {"before":previous,"after":after,"state":next,"receipt":fingerprint(state)}

# Upgrade of a separately validated legacy import. The caller derives
# surviving donor IDs from the trusted authored layout and independently
# validated native staging world, never from a saved species assertion.
static func plan_expand_manifest(previous:Dictionary,next_manifest:Dictionary,state:Dictionary,validated_donors:Array)->Dictionary:
 if not state.has_all(["stock","stamp","hosts","destroyed"]) or state.size()!=4 or not _valid_manifest(next_manifest):return {}
 var before:=partition(previous,state.stock,state.stamp,state.hosts,state.destroyed)
 if before.is_empty():return {}
 for token:String in previous:
  if next_manifest.get(token)!=previous[token]:return {}
 var next:=state.duplicate(true)
 for token:String in next_manifest:
  if previous.has(token):continue
  var donor:String=next_manifest[token].donor
  if not validated_donors.has(donor) or not next.hosts.has(donor):return {}
  next.hosts[donor][token]=next_manifest[token].module.duplicate(true)
 var after:=partition(next_manifest,next.stock,next.stamp,next.hosts,next.destroyed)
 if after.is_empty():return {}
 return {"before":before,"after":after,"state":next,"receipt":fingerprint(state)}

# A receipt is derived from actual native handles supplied by the caller,
# not a saved row. Distinct physical bodies cannot reuse a native identity.
# Legacy receipt encoding remains separate until the history migration.
static func _handle(v:Variant)->bool:
 return v is String and v.is_valid_int() and v.to_int()>0 and str(v.to_int())==v
static func native_receipt(manifest:Dictionary,state:Dictionary,native:Dictionary,bank_id:String,tombstones:Dictionary,revision:int)->Dictionary:
 if not state.has_all(["stock","stamp","hosts","destroyed"]) or state.size()!=4 or not _handle(bank_id) or revision<0:return {}
 var owners:=partition(manifest,state.stock,state.stamp,state.hosts,state.destroyed)
 if owners.is_empty():return {}
 var handles:Dictionary={};var tokens:Dictionary={}
 for owner in native:
  if not _ordinary_owner(owner) or not state.hosts.has(owner) or not native[owner] is Array or native[owner].size()!=4:return {}
  var witness:Array=native[owner]
  for h in witness:
   if not _handle(h):return {}
  # Native instance ID is unique between bodies. Different handle domains
  # (RID vs ObjectID) may legitimately contain equal numeric values.
  if handles.has(witness[0]):return {}
  handles[witness[0]]=owner
 if tombstones.size()!=state.destroyed.size():return {}
 for token:String in owners:
  var owner:String=owners[token];var witness:Variant
  match owner:
   BANK,STAMP:witness=[bank_id]
   DESTROYED:
    if not tombstones.has(token) or not tombstones[token] is Array or tombstones[token].is_empty():return {}
    witness=tombstones[token]
   _:
    if not native.has(owner):return {}
    witness=native[owner]
  tokens[token]={"owner":owner,"witness":witness.duplicate(true)}
 return {"revision":revision,"tokens":tokens}
static func native_receipt_valid(receipt:Dictionary,manifest:Dictionary,state:Dictionary,native:Dictionary,bank_id:String,tombstones:Dictionary)->bool:
 if receipt.size()!=2 or not receipt.get("revision") is int or receipt.revision<0:return false
 var verified:=native_receipt(manifest,state,native,bank_id,tombstones,receipt.revision)
 return not verified.is_empty() and verified==receipt
# Process-local immutable witness digest. Never trust a digest provided by
# a disk file or a caller instead of the retained real history witness.
static func history_fingerprint(receipt:Dictionary,state:Dictionary,phases:Dictionary)->String:
 return fingerprint({"receipt":receipt,"state":state,"phases":phases})
