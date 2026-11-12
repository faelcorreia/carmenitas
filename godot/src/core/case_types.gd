extends RefCounted

## Minimal case vocabulary for F3. Case generation, warrant matching and the
## prison outcomes belong to later slices; this file only names the shape that
## the pure core will share.

enum CaseStatus {
	UNSOLVED,
	SOLVED,
	FAILED,
}

## Roster and record sizes from the 1986 reference (PLANO.md, estado atual).
const SUSPECT_COUNT: int = 10
const ATTRIBUTE_COUNT: int = 6
const WARRANT_FIELD_COUNT: int = 5
const CITY_COUNT: int = 30
