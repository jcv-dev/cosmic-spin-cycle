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
		"headline": "DE LA SUCIEDAD Y SU LIMPIEZA",
		"lines":
		[
			"ART. 1.º — «SUCIEDAD»: RESIDUO",
			"ESTELAR O CIVIL ADHERIDO A UN MUNDO.",
			"SU ERRADICACIÓN CORRESPONDE AL",
			"OPERARIO DESIGNADO. EL IMPERIO MIRA.",
		],
		"signature": false,
	},
	{
		"id": &"grime",
		"kicker": "LA ROPA",
		"headline": "CLASIFICACIÓN DE MUNDOS",
		"lines":
		[
			"ART. 2.º — PLANETAS, LUNAS Y COMETAS",
			"ENTRAN POR LA CINTA. JÚPITER ES UNA",
			"TOALLA (ANEXO C). LA CLASIFICACIÓN",
			"ES IRREVOCABLE. POR ORDEN IMPERIAL.",
		],
		"signature": false,
	},
	{
		"id": &"branch",
		"kicker": "EL LOCAL",
		"headline": "DEL CENTRO DE TRABAJO",
		"lines":
		[
			"ART. 3.º — TRES CINTAS Y CUATRO",
			"TAMBORES, UN DUCTO. LA PARED OESTE",
			"NO SE MIRA. LAS FUGAS QUE ENTREN",
			"POR ELLA SON DE SU COMPETENCIA.",
		],
		"signature": false,
	},
	{
		"id": &"note",
		"kicker": "LA MÁQUINA",
		"headline": "DEL TAMBOR DE HIGIENE",
		"lines":
		[
			"ART. 4.º — EL TAMBOR ES UN AGUJERO",
			"NEGRO DE BOLSILLO. BORRA, NO FROTA.",
			"EL HOLOGRAMA PIDE COLOR O PATRÓN.",
			"ACERTAR ES OBLIGATORIO. SIN PREMIO.",
		],
		"signature": false,
	},
	{
		"id": &"beat",
		"kicker": "EL RITMO",
		"headline": "DEL COMPÁS OFICIAL",
		"lines":
		[
			"ART. 5.º — TODO TAMBOR CANTA EN SI",
			"BEMOL. A COMPÁS, LA CARGA PESA MENOS",
			"Y LAVA ANTES. FUERA DE COMPÁS, EL",
			"TEJIDO PRESENTA DENUNCIA IMPERIAL.",
		],
		"signature": false,
	},
	{
		"id": &"operator",
		"kicker": "EL EQUIPO",
		"headline": "DEL UNIFORME Y LA CARGA",
		"lines":
		[
			"ART. 6.º — GUANTES Y BOTAS, DE USO",
			"OBLIGATORIO. UN MUNDO POR VIAJE;",
			"EL EXCESO SE SANCIONA. CLÁUSULA 4.2:",
			"NO SOLTAR LA CARGA. LA 4.1 NO EXISTE.",
		],
		"signature": false,
	},
	{
		"id": &"delivery",
		"kicker": "LA DEVOLUCIÓN",
		"headline": "DEL DUCTO Y LOS PUNTOS",
		"lines":
		[
			"ART. 7.º — LA CARGA LIMPIA SUBE POR",
			"EL DUCTO Y SE REGISTRA COMO ESTRELLA",
			"DE SERVICIO. CADA ESTRELLA REPARA",
			"EL TEJIDO. LOS PUNTOS SE AGRADECEN.",
		],
		"signature": false,
	},
	{
		"id": &"turn",
		"kicker": "EL TURNO",
		"headline": "DEL HORARIO Y LAS SANCIONES",
		"lines":
		[
			"ART. 8.º — TURNO DE 00:00 A 06:00.",
			"A LAS SEIS, INSPECCIÓN. LO NO",
			"ENTREGADO SE DESGARRA. ES LA LEY:",
			"«DESGARRO UNIVERSAL». NO ES ACCIDENTE.",
		],
		"signature": true,
	},
]

## Pip's side of the arrival, before the letter opens. One box per entry, advanced with
## Space (D071). The voice is his: short, broke, and already applying for the next job.
const DIALOGUE: Array[String] = [
	"Por fin me contestaron de un trabajo. Ya he enviado 648 hojas de vida.",
	"...",
	"¿La Cooperativa de Higiene Cósmica? ¿Y yo cuándo &%=$% apliqué a eso?",
	(
		"Pero necesito la plata. Los arriendos estelares están muy caros en La Hegemonía "
		+ "desde que gobierna el Magno Abogado-Emperador Abelardus de la Querella-Espiralia."
	),
	"Leamos...",
]

## The one line he gets out once the letter is closed and the job is, legally, his.
const FAREWELL: String = "Pues tocará ir."

## Caption typing speed in characters per second, counted across the whole block.
const TYPE_CPS := 46.0
## Silence after the page turn before the first character appears.
const TYPE_DELAY_S := 0.12
## Body lines a page may carry under its headline (the column fits four at 26 px).
const MAX_BODY_LINES := 4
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


# --- Arrival dialogue and farewell -----------------------------------------


static func dialogue_count() -> int:
	return DIALOGUE.size()


static func dialogue_line(index: int) -> String:
	if DIALOGUE.is_empty():
		return ""
	return DIALOGUE[clampi(index, 0, DIALOGUE.size() - 1)]


static func farewell_line() -> String:
	return FAREWELL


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
