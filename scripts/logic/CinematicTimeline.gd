class_name CinematicTimeline
extends RefCounted
## Vesta's letter as data: eight pages of caption text and the pure functions that type
## them. Pages never advance on their own (D068): the scene moves only when the player
## turns a page, so this file holds no clock — just the copy, the typing curve and the
## text budget.
##
## The letter is Vesta's last shift note to Pip ("yo ya me fui"). Every page answers one
## question the player actually has, in plain Spanish first-person-plural-free manual
## voice, and only then gets to be funny. A `headline` states the one idea; up to three
## `lines` explain it; the `kicker` labels the page. No measure may be named before the
## same page explains it.

## One page:
## `{id: StringName, kicker: String, headline: String, lines: Array[String],
##   signature: bool}`.
## `id` is also the composition key in `IntroCinematic.COMPOSITION_IDS`.
const SHOTS: Array[Dictionary] = [
	{
		"id": &"fabric",
		"kicker": "LA SUCIEDAD",
		"headline": "EL UNIVERSO SE ENSUCIA.",
		"lines":
		[
			"POLVO DE ESTRELLAS, PLASMA Y RESTOS",
			"DE CIVILIZACIONES. TODO ACABA PEGADO",
			"A LOS MUNDOS. POR ESO EXISTE ESTE LOCAL.",
		],
		"signature": false,
	},
	{
		"id": &"grime",
		"kicker": "LA ROPA",
		"headline": "AQUÍ LOS MUNDOS SON ROPA.",
		"lines":
		[
			"PLANETAS, LUNAS Y COMETAS TE LLEGAN",
			"POR LA CINTA. JÚPITER ES UNA TOALLA.",
			"NO LO DISCUTAS, QUE NO HAY TIEMPO.",
		],
		"signature": false,
	},
	{
		"id": &"branch",
		"kicker": "EL LOCAL",
		"headline": "TU LOCAL: BORDE DEL VACÍO.",
		"lines":
		[
			"TRES CINTAS, CUATRO TAMBORES, UN DUCTO.",
			"LA PARED OESTE DA A LA NADA:",
			"DE AHÍ ENTRAN LAS FUGAS. MÍRALAS.",
		],
		"signature": false,
	},
	{
		"id": &"note",
		"kicker": "LA MÁQUINA",
		"headline": "CADA TAMBOR ES UN AGUJERO NEGRO.",
		"lines":
		[
			"DE BOLSILLO. LAVA BORRANDO LA SUCIEDAD.",
			"PIDE UN COLOR O UN PATRÓN:",
			"EL HOLOGRAMA SOBRE LA BOCA LO DICE.",
		],
		"signature": false,
	},
	{
		"id": &"beat",
		"kicker": "EL RITMO",
		"headline": "EL LOCAL TRABAJA EN SI BEMOL.",
		"lines":
		[
			"TODO AGUJERO NEGRO CANTA EN SI BEMOL.",
			"A COMPÁS, TODO PESA MENOS Y LAVA RÁPIDO.",
			"FUERA DE COMPÁS, EL TEJIDO LO COBRA.",
		],
		"signature": false,
	},
	{
		"id": &"operator",
		"kicker": "EL EQUIPO",
		"headline": "GUANTES Y BOTAS MAGNÉTICAS.",
		"lines":
		[
			"LEVANTAS MUNDOS DE TRES TONELADAS.",
			"UNO POR VIAJE. EL MANUAL LO LLAMA",
			"«CLÁUSULA 4.2». NO PREGUNTES POR LA 4.1.",
		],
		"signature": false,
	},
	{
		"id": &"delivery",
		"kicker": "LA DEVOLUCIÓN",
		"headline": "LO LIMPIO SUBE POR EL DUCTO.",
		"lines":
		[
			"SALE AL CIELO Y SE ENCIENDE COMO",
			"ESTRELLA NUEVA. PAGA PUNTOS Y ARREGLA",
			"EL TEJIDO. ES LO ÚNICO QUE LO ARREGLA.",
		],
		"signature": false,
	},
	{
		"id": &"turn",
		"kicker": "EL TURNO",
		"headline": "TIENES DE 00:00 A 06:00.",
		"lines":
		[
			"OCHO MINUTOS. A LAS SEIS ABREN.",
			"LO QUE NO ESTÉ ENTREGADO SE DESGARRA:",
			"«DESGARRO UNIVERSAL», DICE EL ACTA.",
		],
		"signature": true,
	},
]

## Caption typing speed in characters per second, counted across the whole block.
const TYPE_CPS := 46.0
## Silence after the page turn before the first character appears.
const TYPE_DELAY_S := 0.12
## Body lines a page may carry under its headline (the column fits three at 24 px).
const MAX_BODY_LINES := 3
## Widest a headline or a body line may measure inside the letter column.
const MAX_TEXT_W := 500.0
## Widest the page label may measure.
const MAX_KICKER_W := 460.0

# --- Page lookup ------------------------------------------------------------


static func page_count() -> int:
	return SHOTS.size()


static func page(index: int) -> Dictionary:
	if SHOTS.is_empty():
		return {}
	return SHOTS[clampi(index, 0, SHOTS.size() - 1)]


static func id_of(index: int) -> StringName:
	return StringName(page(index).get("id", &""))


## The page label: "PÁGINA 3 DE 8 · LA ROPA".
static func kicker_of(index: int) -> String:
	return (
		"PÁGINA %d DE %d · %s"
		% [
			clampi(index, 0, maxi(page_count() - 1, 0)) + 1,
			page_count(),
			String(page(index).get("kicker", "")),
		]
	)


static func headline_of(index: int) -> String:
	return String(page(index).get("headline", ""))


## Body lines of the page, as a typed copy (never the const array itself).
static func lines_of(index: int) -> Array[String]:
	var out: Array[String] = []
	for line: Variant in page(index).get("lines", []):
		out.append(String(line))
	return out


## True only on the last page, where Vesta signs the letter.
static func has_signature(index: int) -> bool:
	return bool(page(index).get("signature", false))


## Everything the page types, in reading order: headline first, then the lines.
static func slots_of(index: int) -> Array[String]:
	var out: Array[String] = [headline_of(index)]
	for line in lines_of(index):
		out.append(line)
	return out


# --- Typing curve -----------------------------------------------------------


## Characters of the page typed after `page_time` seconds on it. `instant` is the
## reduce-motion path and the QA hook: the whole block is simply there.
static func typed_chars_of(index: int, page_time: float, instant: bool = false) -> int:
	if instant:
		return block_length(index)
	var shown := int(floor((page_time - TYPE_DELAY_S) * TYPE_CPS))
	return clampi(shown, 0, block_length(index))


## Visible part of slot `slot` (0 = headline, 1.. = body lines) of the page. Slots type
## one after another, so a half-typed line never leaves the next one hanging.
static func typed_slot_of(index: int, slot: int, page_time: float, instant: bool = false) -> String:
	var slots := slots_of(index)
	if slot < 0 or slot >= slots.size():
		return ""
	var before := 0
	for cursor in range(slot):
		before += slots[cursor].length() + 1
	var shown := clampi(typed_chars_of(index, page_time, instant) - before, 0, slots[slot].length())
	return slots[slot].substr(0, shown)


## Number of slots fully typed; the view dims the one still typing.
static func full_slots_of(index: int, page_time: float, instant: bool = false) -> int:
	var slots := slots_of(index)
	var typed := typed_chars_of(index, page_time, instant)
	var before := 0
	for slot in range(slots.size()):
		before += slots[slot].length() + 1
		if typed < before:
			return slot
	return slots.size()


## Whole page typed: the page-turn hint may light up.
static func typed_out(index: int, page_time: float, instant: bool = false) -> bool:
	return full_slots_of(index, page_time, instant) >= slots_of(index).size()


## Total characters of a page (headline plus lines, with a separator per slot).
static func block_length(index: int) -> int:
	var total := 0
	for slot in slots_of(index):
		total += slot.length() + 1
	return total
