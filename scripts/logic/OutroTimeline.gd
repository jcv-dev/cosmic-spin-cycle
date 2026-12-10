class_name OutroTimeline
extends RefCounted
## The two actas that close a shift, as data and pure functions (D077).
##
## The intro is Vesta's regulation; this is the document the branch files when the shift
## ends. Same paper, same voice, opposite outcome: `ACTA DE CIERRE` for a closed shift,
## `ACTA DE SINIESTRO` for a Universal Tear. Nothing here touches the tree, reads
## `Settings`, rolls a die or owns a clock: the scene is a function of `t`, and every line
## is built from the `result` dictionary `MainLevel` already emits.
##
## Copy rules live in `docs/FEEDBACK_RESEARCH.md` §9 and `docs/LORE.md` §10: uppercase,
## short sentences, no exclamations, no second person, losing is an acta and not a
## humiliation. The acta addresses `OPERARIO 07`, never the player.

const OUTCOME_VICTORY := &"victory"
const OUTCOME_DEFEAT := &"defeat"

## Both closers run twelve seconds: three acts of four, the same rhythm as the shot list
## in `docs/FEEDBACK_RESEARCH.md` §9.6.
const VICTORY_S := 12.0
const DEFEAT_S := 12.0
## The press that ended the shift must not also skip the acta it opened.
const SKIP_GRACE_S := 0.8

## Act I: the room, quiet or damaged. Act II: the consequence (chute / drums stop).
const ACT_ONE_END_S := 3.5
const ACT_TWO_END_S := 6.5
## The sheet has landed and the fade to black begins.
const ACTA_RISE_S := 0.65
const FADE_IN_S := 0.4
const FADE_OUT_START_S := 11.4
## 12.0 - 11.4: the last frame is black in both outcomes.
const FADE_OUT_S := 0.6

## Text reveal: the document title and headline land with the paper; the six body lines
## follow one by one, then one hard stamp.
const ACTA_TEXT_START_S := 7.15
const LINE_START_S := 7.25
## The six lines land well before the stamp: 0.36 s apart, 0.22 s each to fade in.
const LINE_STEP_S := 0.36
const LINE_FADE_S := 0.22
## The stamp is the last thing on the paper, with 2 s of quiet before the fade.
const STAMP_S := 9.35
const STAMP_FADE_S := 0.12

## The drums of the defeat stop one per beat of the house tempo (phase-1 105 BPM).
const STOP_BEAT_BPM := 105.0
const DRUM_STOP_STEP_S := 60.0 / STOP_BEAT_BPM

## Victory closes at the shift's legal end (LORE §8); defeat prints the real failure time.
const VICTORY_CLOCK := "06:00"
const DOC_TITLE_WIN := "ACTA DE CIERRE"
const DOC_TITLE_LOSS := "ACTA DE SINIESTRO"
const HEADLINE_WIN := "TURNO CERRADO"
const HEADLINE_LOSS := "DESGARRO UNIVERSAL"
const STAMP_WIN := "CONFORME"
const STAMP_LOSS := "NO CONFORME"
const LETTERHEAD := "COOPERATIVA IMPERIAL DE HIGIENE CÓSMICA"
const LETTERHEAD_SUB := "DIRECCIÓN IMPERIAL · SUCURSAL BORDE DEL VACÍO"
const FOOTER_TEMPLATE := "OPERARIO 07 · PEDIDO %d"
const SKIP_HINT := "ESC SALTAR · ESPACIO SALTAR"
const ACTA_LINE_COUNT := 6
## The acta column in `OutroCinematic` is 620 px wide at FONT_BODY; the copy must fit it.
const MAX_ACTA_TEXT_W := 620.0

## Counts are clamped so a pathological run can never push a line past the 48-character
## budget the acta column is measured against.
const MAX_COUNT := 999
const MAX_PERCENT := 100

# --- Outcome and clock -------------------------------------------------------


## `victory` in the result is the only switch; anything else (including a missing key)
## files a tear, because an unread result must never award a CONFORME.
static func outcome_for(result: Dictionary) -> StringName:
	return OUTCOME_VICTORY if bool(result.get("victory", false)) else OUTCOME_DEFEAT


static func normalise_outcome(outcome: StringName) -> StringName:
	return OUTCOME_VICTORY if outcome == OUTCOME_VICTORY else OUTCOME_DEFEAT


static func duration_for(outcome: StringName) -> float:
	return VICTORY_S if normalise_outcome(outcome) == OUTCOME_VICTORY else DEFEAT_S


static func doc_title(outcome: StringName) -> String:
	return DOC_TITLE_WIN if normalise_outcome(outcome) == OUTCOME_VICTORY else DOC_TITLE_LOSS


static func headline(outcome: StringName) -> String:
	return HEADLINE_WIN if normalise_outcome(outcome) == OUTCOME_VICTORY else HEADLINE_LOSS


static func stamp_text(outcome: StringName) -> String:
	return STAMP_WIN if normalise_outcome(outcome) == OUTCOME_VICTORY else STAMP_LOSS


## Victory is fixed at 06:00; defeat prints the shift's real failure time.
static func close_clock(outcome: StringName, result: Dictionary) -> String:
	if normalise_outcome(outcome) == OUTCOME_VICTORY:
		return VICTORY_CLOCK
	return Config.clock_string(_number(result, "shift_time", 0.0))


## Only a positive order number is printed; a zero seed would be a blank field.
static func footer(result: Dictionary) -> String:
	var seed := _integer(result, "seed", 0)
	if seed <= 0:
		return ""
	return FOOTER_TEMPLATE % seed


# --- The acta copy -----------------------------------------------------------


## The six lines of the acta, in reading order. Every number comes from `result`; the
## words are fixed so the two documents can be reviewed and tested as copy.
static func acta_lines(outcome: StringName, result: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if normalise_outcome(outcome) == OUTCOME_VICTORY:
		lines.append("CIERRE A LAS %s." % VICTORY_CLOCK)
		lines.append("SE ENTREGARON %d MUNDOS LIMPIOS AL DUCTO." % _count(result, "delivered"))
		lines.append(
			"PRECISIÓN %d%%. FALLOS %d." % [_accuracy_percent(result), _count(result, "miss")]
		)
		lines.append("ESTABILIDAD REGISTRADA: %d%%." % _stability_percent(result))
		lines.append("NO SE DECLARA DESGARRO.")
		lines.append("EL PRÓXIMO TURNO ES A LAS 00:00.")
	else:
		lines.append("CIERRE A LAS %s." % close_clock(OUTCOME_DEFEAT, result))
		# A tear is total: the acta never prints a surviving percentage.
		lines.append("ESTABILIDAD REGISTRADA: 0%.")
		lines.append("SE DECLARA DESGARRO UNIVERSAL.")
		lines.append("NO PROCEDE PRÓRROGA.")
		lines.append("LA CARGA NO ENTREGADA SE DESGARRA.")
		lines.append("NO ES ACCIDENTE. ES LA LEY.")
	return lines


# --- Reveal curve ------------------------------------------------------------


## True once the sheet belongs in the shot. Before this the room is the only image.
static func acta_visible(t: float) -> bool:
	return t >= ACT_TWO_END_S


## 0→1 while the sheet rises from the bottom; 1 once it has landed.
static func acta_rise(t: float) -> float:
	return clampf((t - ACT_TWO_END_S) / ACTA_RISE_S, 0.0, 1.0)


## Opacity of body line `index` at time `t`, 0 before its beat and 1 once it has landed.
static func line_alpha(t: float, index: int) -> float:
	if index < 0 or index >= ACTA_LINE_COUNT:
		return 0.0
	var start := LINE_START_S + float(index) * LINE_STEP_S
	return clampf((t - start) / LINE_FADE_S, 0.0, 1.0)


## Whether body line `index` has started to appear (the view uses it for `visible`).
static func line_reveal(t: float, index: int) -> bool:
	return line_alpha(t, index) > 0.0


## The stamp lands hard and late, once every line is already on the paper.
static func stamp_alpha(t: float) -> float:
	return clampf((t - STAMP_S) / STAMP_FADE_S, 0.0, 1.0)


## Black veil: 1 at the first and last frame, 0 through the two acts. The sheet itself
## never fades, so the document is always readable once it lands.
static func fade_alpha(t: float) -> float:
	if t <= 0.0:
		return 1.0
	if t < FADE_IN_S:
		return 1.0 - t / FADE_IN_S
	if t < FADE_OUT_START_S:
		return 0.0
	return clampf((t - FADE_OUT_START_S) / FADE_OUT_S, 0.0, 1.0)


# --- Number formatting -------------------------------------------------------


## Clamped integer count (delivered, misses). Never negative, never wide enough to break
## the 48-character line budget.
static func _count(result: Dictionary, key: String) -> int:
	return clampi(_integer(result, key, 0), 0, MAX_COUNT)


## Percentage from a 0..1 accuracy, rounded to whole percent.
static func _accuracy_percent(result: Dictionary) -> int:
	var value := _number(result, "accuracy", 0.0)
	return clampi(roundi(clampf(value, 0.0, 1.0) * 100.0), 0, MAX_PERCENT)


## Stability is already a 0..100 percentage in `result`; clamp, never multiply.
static func _stability_percent(result: Dictionary) -> int:
	var value := _number(result, "stability", 0.0)
	return clampi(roundi(value), 0, MAX_PERCENT)


static func _integer(result: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = result.get(key, fallback)
	if typeof(value) == TYPE_INT:
		return value
	if typeof(value) == TYPE_FLOAT:
		return roundi(value)
	return fallback


static func _number(result: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = result.get(key, fallback)
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return float(value)
	return fallback
