"""Use the same input units and require the same proofs in both timing drivers."""
from dataclasses import dataclass, replace
from pathlib import Path

from contracts import init, pool, ranges


GRAPH = "vox-machine-graph-1"


@dataclass(frozen=True)
class Program:
    folder: Path
    units: tuple
    claims: list
    driver: str
    expected: list
    arguments_at_run: tuple = ()
    runtime: tuple = ()
    proof_format: str = ""
    provider: Path | None = None

    def folder_for(self, unit):
        if self.provider and unit == self.units[0]:
            return self.provider
        return self.folder

    def proved(self, record):
        """Check the claims and format of a proof made now.

        The saved measurements predate separate library proofs. There the
        claims of a library appear in its caller's proof, under `Provider`.
        """
        claims, expected = self.claims, self.proof_format
        if record["format"] == GRAPH and len(self.units) > 1:
            claims, expected = [name for name in claims if not name.startswith("Provider.")], GRAPH
        return record["claims"] == claims and (not expected or record["format"] == expected)

    def arguments(self, root=None):
        source = root or self.folder.resolve()
        client = source / (self.units[-1] + ".ml")
        if len(self.units) == 1:
            return [client]
        other = root or self.folder_for(self.units[0]).resolve()
        return [client, "--using", other / (self.units[0] + ".ml")]


FOREST = Program(Path("examples/programs"), ("shapes",), ["law_mirror", "law_rightmost"],
                 "forest.ml", [1024, 8])
CIRCUIT = Program(Path("examples/circuit"), ("polarity", "circuit"),
                  ["Link.Provider.law_convert", "Proof.law_restored", "Link.linked_restored"],
                  "routes.ml", [32768, 14])
CURSOR = Program(Path("examples/bounds"), ("cursor",),
                 ["Code.safe_advance", "Code.safe_retreat", "Code.check_forward",
                  "Code.safe_next", "Code.safe_cycle", "Code.safe_previous",
                  "Code.check_reversible", "law_advance"], "positions.ml", [262144, 128], ("1",))
GROUPED = replace(CURSOR, expected=[1024, 128], arguments_at_run=("256",))

SCHEDULER = ["Code.Parallel." + n for n in init.claims]
RUNTIME = ("aurox", "aurox__Parallel")

SAMPLES = Program(Path("examples/parallel"), ("samples",),
                  ["Code.safe_raise_one", "Code.safe_adjust", "Code.check_monotone",
                   "Code.safe_peaks", "Code.safe_accept", "Code.safe_copy", "law_copy",
                   *SCHEDULER],
                  "readings.ml", [262144, 0], ("0",), RUNTIME)
INVALID = replace(SAMPLES, expected=[262144, 1], arguments_at_run=("1",))

ADJUST = Program(Path("examples/arithmetic"), ("adjust",),
                 ["Code.safe_add", "Code.safe_reverse", "Code.safe_plus", "Code.safe_minus",
                  "Code.check_undo", "Code.safe_shift", "Code.check_monotone", *SCHEDULER],
                 "adjustments.ml", [262144, 0], ("0",), RUNTIME)
MONOTONE = replace(ADJUST, expected=[262144, 1], arguments_at_run=("1",))

CHANNEL = Program(Path("examples/data"), ("channel",),
                  ["Code.check_agrees", "Code.check_available"], "channels.ml", [1024, 256])
PACK = Program(Path("examples/data"), ("pack",),
               ["proof_full", "law_compact"], "packets.ml", [1024, 256])

BUMP = Program(Path("examples/optional"), ("readings",),
               ["Code.safe_bump", "Code.safe_batch", "Code.check_correct", "Code.safe_require",
                *SCHEDULER],
               "optional.ml", [262144, 0], ("0",), RUNTIME)
CORRECT = replace(BUMP, expected=[262144, 1], arguments_at_run=("1",))

COUNTS = Program(Path("examples/contracts"), ("counts",),
                 ["Code.safe_valid", "Code.safe_selected", "Code.contract_read", "Code.safe_batch",
                  "Code.check_correct", *SCHEDULER],
                 "counters.ml", [262144, 0], ("0",), RUNTIME)
SELECTED = replace(COUNTS, expected=[262144, 1], arguments_at_run=("1",))

SHELF = ["Provider." + n for n in ("Code.safe_within", "Code.safe_empty", "Code.safe_ready",
                                  "Code.safe_shipped", "Code.contract_ship", "proof_take")]
RESERVE = Program(Path("examples/dispatch"), ("shelf", "dispatch"),
                  [*SHELF, "Code.safe_reserve", "Code.safe_batch", "Code.check_correct", "Code.safe_require",
                   *SCHEDULER],
                  "reserve.ml", [262144, 0], ("0",), RUNTIME)
STOCK = replace(RESERVE, expected=[262144, 1], arguments_at_run=("1",))

BADGES = Program(Path("examples/records"), ("badge",),
                 ["Code.check_correct", "Code.check_blocked", "Code.check_unchanged",
                  "proof_closed", "law_suspend", "law_transfer", "law_suspend_all"],
                 "badges.ml", [1024, 256], ("all",))
CLOSED = replace(BADGES, arguments_at_run=("closed",))

ALBUM = Program(Path("examples/album"), ("album",),
                ["Code.check_filled", "law_fill"], "pages.ml", [1024, 8], ("balanced",))
SPINE = replace(ALBUM, expected=[1024, 255], arguments_at_run=("spine",))

ONCE = Program(Path("examples/pipeline"), ("pipeline",),
               ["Code.check_keeps_length", "law_once"], "fusion.ml", [1024, 256], ("once",))
TWICE = replace(ONCE, arguments_at_run=("twice",))

SPLIT = Program(Path("examples/columns"), ("columns",),
                ["Code.contract_split", "law_split"], "tables.ml", [1024, 256], ("split",))
JOIN = replace(SPLIT, arguments_at_run=("join",))

SUFFIXES = Program(Path("examples/inbox"), ("inbox",),
                   ["Code.contract_first", "Code.calls_peek", "Code.check_safe",
                    "Code.calls_suffixes", "law_suffixes"], "queues.ml", [1024, 256], ("suffixes",))
WRAPPED = replace(SUFFIXES, arguments_at_run=("wrapped",))

TIMERS = Program(Path("examples/timers"), ("timers",),
                 ["Code.safe_running", "Code.contract_tick", "Code.safe_left",
                  "Code.safe_timers", "Code.check_valid", "Code.check_terminal",
                  "Code.check_closed", "law_close", *SCHEDULER],
                 "timeouts.ml", [262144, 0], ("0",), RUNTIME, "vox-mixed-1")
VALID = replace(TIMERS, expected=[262144, 1], arguments_at_run=("1",))

POOLED = ["Code.Parallel." + name for name in pool.claims]
BATCHES = Program(Path("examples/pools"), ("batches",),
                  ["Code.safe_bump", "Code.safe_batch", "Code.check_correct",
                   "Code.safe_require", "proof_repeat", "proof_verify_batch",
                   *POOLED],
                  "reuse.ml", [262144, 0], ("0",), RUNTIME)
REUSE = replace(BATCHES, expected=[262144, 1], arguments_at_run=("1",))
CONTROL = replace(BATCHES, expected=[262144, 2], arguments_at_run=("2",))
RECHECK = replace(BATCHES, expected=[262144, 3], arguments_at_run=("3",))

PARTNERS = Program(Path("examples/duals"), ("duals",),
                   ["Code.safe_partners", "Code.check_validate", "Code.check_compatible",
                    "law_peer", *POOLED], "plans.ml", [1024, 0], ("0",), RUNTIME, "vox-mixed-1")
VALIDATE = replace(PARTNERS, expected=[1024, 1], arguments_at_run=("1",))

FREEZE = Program(Path("examples/teams"), ("badge", "roster"),
                 [*("Provider." + name for name in BADGES.claims),
                  "Code.safe_freeze", "Code.check_review", "Code.check_singles", *POOLED],
                 "teams.ml", [1024, 0], ("0",), RUNTIME, provider=BADGES.folder)
REVIEW = replace(FREEZE, expected=[1024, 1], arguments_at_run=("1",))

FINE = Program(Path("examples/settings"), ("decoder",),
               ["Code.safe_decode_batch", "Code.check_audit", "Code.check_lossless", *POOLED],
               "sizes.ml", [262144, 1], ("1",), RUNTIME, "vox-mixed-1")
COARSE = replace(FINE, expected=[262144, 256], arguments_at_run=("256",))

CLAMP = Program(Path("examples/sensors"), ("gauge", "survey"),
                ["Provider.Code.check_clean", "Provider.law_clamp",
                 "Code.safe_batch", "Code.check_audit", *POOLED],
                "sensors.ml", [262144, 0], ("0",), RUNTIME)
CLEAN = replace(CLAMP, expected=[262144, 1], arguments_at_run=("1",))

BANDS = Program(Path("examples/bands"), ("band",),
                ["Code.safe_allowed", "Code.safe_advanced", "Code.contract_next",
                 "Code.check_exact", "Code.safe_batch", "Code.check_audit", "law_next", *POOLED],
                "bands.ml", [262144, 0], ("0",), RUNTIME, "vox-mixed-1")
EXACT = replace(BANDS, expected=[262144, 1], arguments_at_run=("1",))

QUOTAS = Program(Path("examples/quotas"), ("quota",),
                 ["Code.safe_empty", "Code.safe_open_slot", "Code.safe_correct",
                  "Code.contract_reserve", "Code.safe_first", "Code.check_valid",
                  "Code.safe_batch", "Code.check_audit", "law_reserve", *POOLED],
                 "quotas.ml", [262144, 0], ("0",), RUNTIME, "vox-mixed-1")
OPENINGS = replace(QUOTAS, expected=[262144, 1], arguments_at_run=("1",))

BINS = Program(Path("examples/inventory"), ("bins",),
               ["Code.safe_available", "Code.safe_picked", "Code.contract_pick",
                "Code.check_agrees", "Code.safe_batch", "Code.check_audit", "law_pick", *POOLED],
               "inventory.ml", [262144, 0], ("0",), RUNTIME, "vox-mixed-1")
PICKS = replace(BINS, expected=[262144, 1], arguments_at_run=("1",))

PIXELS = Program(Path("examples/pixels"), ("rgb",),
                 ["Code.safe_within", "Code.safe_blue_at", "Code.contract_blue", "Code.safe_channel",
                  "Code.check_exact", "Code.safe_gather", "Code.check_audit", *POOLED],
                 "pixels.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
OFFSETS = replace(PIXELS, expected=[262144, 1], arguments_at_run=("1",))

MARKED = Program(Path("examples/parcel"), ("parcel",),
                 ["Code.check_ready", "Code.check_sent", "law_address", "law_pick", "law_priority"],
                 "letters.ml", [1024, 256], ("marked",))
FRESH = replace(MARKED, arguments_at_run=("fresh",))

SCAN = Program(Path("examples/shift"), ("shift",),
               ["Code.calls_select", "Code.check_eligible", "law_select", "law_scan"],
               "shifts.ml", [1024, 256], ("scan",))
COLLECT = replace(SCAN, arguments_at_run=("collect",))

TICKS = Program(Path("examples/meter"), ("dial",),
                ["Code.safe_exact", "Code.contract_tick", "Code.safe_inside", "Code.contract_cell",
                 "Code.safe_read", "Code.safe_batch", "Code.safe_strict", "Code.safe_sample", *POOLED],
                "meters.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
FETCH = replace(TICKS, expected=[262144, 1], arguments_at_run=("1",))

PRESS = Program(Path("examples/panel"), ("panel",),
                ["Code.safe_correct", "Code.safe_advance", "Code.contract_press",
                 "Code.contract_again", *POOLED],
                "panels.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
AGAIN = replace(PRESS, expected=[262144, 1], arguments_at_run=("1",))

LINES = Program(Path("examples/rows"), ("rows",),
                ["Code.safe_positive", "Code.safe_numbered", "Code.contract_number_rows",
                 "Code.safe_matches", "Code.contract_paint", *POOLED],
                "images.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
PAINT = replace(LINES, expected=[262144, 1], arguments_at_run=("1",))

LIGHT = Program(Path("examples/levels"), ("levels",),
                ["Code.safe_clip", "Code.safe_normalize", "Code.safe_invert", *POOLED],
                "brightness.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
DARK = replace(LIGHT, expected=[262144, 1], arguments_at_run=("1",))

PRIOR = Program(Path("examples/signal"), ("signal",),
                ["Code.safe_clip", "Code.safe_change", "Code.safe_before", "Code.safe_after", *POOLED],
                "neighbors.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
AHEAD = replace(PRIOR, expected=[262144, 1], arguments_at_run=("1",))

DEFAULTS = Program(Path("examples/defaults"), ("config",),
                   ["Code.safe_present", "Code.contract_extract", "Code.safe_chosen",
                    "Code.contract_read", "Code.contract_choose", "Code.safe_expected",
                    "Code.contract_fill", "Code.contract_select", *POOLED],
                   "defaults.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
BRANCHES = replace(DEFAULTS, expected=[262144, 1], arguments_at_run=("1",))

RECENT = Program(Path("examples/window"), ("window",),
                 ["Code.safe_keep_count", "Code.safe_clean", "Code.safe_nonnegative",
                  "Code.contract_clamp", "Code.safe_kept", "Code.contract_recent",
                  "Code.contract_positions", "Code.contract_together", *POOLED],
                 "histories.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
POSITIONS = replace(RECENT, expected=[262144, 1], arguments_at_run=("1",))

LIMIT = Program(Path("examples/limiter"), ("limiter",),
                ["Code.safe_ordered", "Code.safe_within", "Code.contract_direct",
                 "Code.contract_limit", "Code.contract_clipped", "Code.contract_audit", *POOLED],
                "limiting.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
CLIPPED = replace(LIMIT, expected=[262144, 1], arguments_at_run=("1",))

DEPOSITS = Program(Path("examples/ledger"), ("ledger",),
                   ["Code.safe_counted", "Code.safe_within", "Code.contract_count",
                    "Code.safe_credit", "Code.safe_valid", "Code.safe_retained", "Code.safe_covered",
                    "Code.contract_total"], "statements.ml", [1024, 0], ("0",),
                   proof_format="vox-machine-1")
BALANCES = replace(DEPOSITS, expected=[1024, 1], arguments_at_run=("1",))

TURNLOOP = Program(Path("examples/turnstile"), ("gate",),
                   ["Code.safe_valid", "Code.safe_bounded", "Code.safe_progress",
                    "Code.safe_within", "Code.safe_moved", "Code.contract_count",
                    "Code.contract_accumulate"], "turnstile.ml", [1024, 0], ("0",),
                   proof_format="vox-machine-1")
TURNFOLD = replace(TURNLOOP, expected=[1024, 1], arguments_at_run=("1",))

DEVELOP = Program(Path("examples/exposure"), ("film",),
                  ["Code.safe_calibrated", "Code.safe_correct", "Code.safe_allowed",
                   "Code.contract_level", "Code.contract_develop", "Code.contract_direct"],
                  "exposure.ml", [256, 0], ("0",), proof_format="vox-machine-1")
EXPOSE = replace(DEVELOP, expected=[256, 1], arguments_at_run=("1",))

ONLINE = Program(Path("examples/probes"), ("probe",),
                 ["Code.safe_inside", "Code.contract_reading", "Code.contract_enabled",
                  "Code.safe_some", "Code.safe_none", "Code.safe_correct", "Code.contract_sample"],
                 "probes.ml", [262144, 0], ("0",), proof_format="vox-machine-1")
PARTIAL = replace(ONLINE, expected=[262144, 1], arguments_at_run=("1",))

INVERSE = Program(Path("examples/negative"), ("negative",),
                  ["Code.safe_inverted", "Code.contract_original", "Code.contract_direct",
                   "Code.contract_batch", *POOLED],
                  "negative_image.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
INVERTED = replace(INVERSE, expected=[262144, 1], arguments_at_run=("1",))

SLICES = Program(Path("examples/words"), ("words",),
                 ["Code.safe_begins", "Code.contract_mark", "Code.contract_direct",
                  "Code.contract_per_item", *("Code.Parallel." + name for name in ranges.claims)],
                 "word_boundaries.ml", [262144, 0], ("0",),
                 (*RUNTIME, "aurox__Scheduler"), "vox-parallel-1")
ITEMS = replace(SLICES, expected=[262144, 1], arguments_at_run=("1",))

THERMAL = replace(SLICES, folder=Path("examples/heat"), units=("heat",),
                  claims=["Code.safe_marked", "Code.contract_scan", "Code.contract_fixed",
                          "Code.contract_tiles", "Code.contract_items", "Code.contract_direct",
                          *("Code.Parallel." + name for name in ranges.claims)],
                  driver="heat_scan.ml")
TUNED = replace(THERMAL, expected=[262144, 1], arguments_at_run=("1",))

RISING = replace(SLICES, folder=Path("examples/edges"), units=("edges",),
                 claims=["Code.safe_direct", "Code.contract_serial",
                         "Code.contract_fresh", "Code.contract_reuse",
                         *("Code.Parallel." + name for name in ranges.claims)],
                 driver="edges_scan.ml")
EDGES = replace(RISING, expected=[262144, 1], arguments_at_run=("1",))

EARLY = Program(Path("examples/latency"), ("timings",),
                ["Code.safe_too_slow", "Code.contract_slow", "Code.safe_negative",
                 "Code.safe_clock_error", "Code.safe_missing"],
                "requests.ml", [1024, 0], ("0",), proof_format="vox-machine-1")
LAST = replace(EARLY, expected=[1024, 1], arguments_at_run=("1",))

PRICE = Program(Path("examples/offers"), ("quotes",),
                ["Code.safe_funded", "Code.safe_affordable", "Code.contract_price",
                 "Code.contract_position", "Code.safe_withdrawn"],
                "bids.ml", [1024, 0], ("0",), proof_format="vox-machine-1")
LOCATE = replace(PRICE, expected=[1024, 1], arguments_at_run=("1",))

READY = Program(Path("examples/frames"), ("frames",),
                ["Code.safe_fits", "Code.safe_invalid", "Code.contract_ready",
                 "Code.contract_rejected", "Code.safe_incomplete"],
                "frame_sizes.ml", [1024, 0], ("0",), proof_format="vox-machine-1")
REFUSE = replace(READY, expected=[1024, 1], arguments_at_run=("1",))

INCREMENT = Program(Path("examples/counters"), ("counters",),
                    ["Code.safe_usable", "Code.contract_increment", "Code.contract_batch",
                     "Code.safe_present", "Code.contract_extract", *POOLED],
                    "advancing.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
PREFLIGHT = replace(INCREMENT, expected=[262144, 1], arguments_at_run=("1",))

ADMIT = Program(Path("examples/intake"), ("intake",),
                ["Code.safe_valid", "Code.safe_later", "Code.contract_advance", "Code.entry_try_advance",
                 "Code.safe_present", "Code.safe_original", "Code.contract_copy", "Code.entry_collect"],
                "admission.ml", [1024, 0], ("0",), proof_format="vox-machine-1")
DECLINE = replace(ADMIT, expected=[1024, 1], arguments_at_run=("1",))

UNPACK = Program(Path("examples/telemetry"), ("telemetry",),
                 ["Code.safe_complete", "Code.safe_same", "Code.contract_unpack", "Code.entry_direct",
                  "Code.contract_gather", "Code.entry_collect", *SCHEDULER],
                 "accept_batch.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
INCOMPLETE = replace(UNPACK, expected=[262144, 1], arguments_at_run=("1",))

ONEFRAME = Program(Path("examples/photos"), ("photos",),
                  ["Code.safe_pixels", "Code.safe_inverted", "Code.contract_loop", "Code.entry_direct",
                   "Code.contract_frame", "Code.entry_fresh", "Code.contract_next", "Code.entry_reuse",
                   *POOLED], "negatives.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
ROLL = replace(ONEFRAME, expected=[262144, 1], arguments_at_run=("1",))

NARROW = Program(Path("examples/tickets"), ("tickets",),
                 ["Code.safe_valid", "Code.safe_advances", "Code.contract_step", "Code.entry_direct",
                  "Code.contract_once", "Code.entry_fresh", "Code.contract_batch", "Code.entry_next",
                  *POOLED], "tickets_run.ml", [262144, 0], ("0",), RUNTIME, "vox-parallel-1")
WIDE = replace(NARROW, expected=[262144, 1], arguments_at_run=("1",))

VOLUME = Program(Path("examples/radio"), ("radio",),
                 ["Code.safe_nonnegative", "Code.safe_correct", "Code.contract_limit"],
                 "sound_levels.ml", [262144, 0], ("0",), proof_format="vox-machine-1")
LOUD = replace(VOLUME, expected=[262144, 1], arguments_at_run=("1",))

CINEMA = Program(Path("examples/cinema"), ("timeline", "player"),
                 ["Provider.Code.safe_valid", "Provider.Code.safe_at_end", "Provider.Code.safe_follows",
                  "Provider.Code.contract_advance", "Code.safe_next", "Code.check_wraps"],
                 "cinema.ml", [262144, 0], ("0",), proof_format="vox-machine-link-1")
OFFSCREEN = replace(CINEMA, expected=[262144, 1], arguments_at_run=("1",))

POSTAGE = Program(Path("examples/postage"), ("rate", "cart"),
                  ["Provider.Code.safe_valid", "Provider.Code.safe_standard",
                   "Provider.Code.contract_quote", "Code.safe_postage", "Code.check_handles"],
                  "postage.ml", [262144, 0], ("0",), proof_format="vox-machine-link-1")
REFUNDS = replace(POSTAGE, expected=[262144, 1], arguments_at_run=("1",))

FARES = Program(Path("examples/fares"), ("fare", "gate"),
                ["Provider.Code.safe_valid", "Provider.Code.safe_standard", "Provider.Code.safe_adult",
                 "Provider.Code.safe_correct", "Provider.Code.contract_ticket",
                 "Code.safe_buy", "Code.check_allowed"],
                "fares.ml", [262144, 0], ("0",), proof_format="vox-machine-link-1")
THRESHOLDS = replace(FARES, expected=[262144, 1], arguments_at_run=("1",))

BUILDS = {"circuit": CIRCUIT, "cursor": CURSOR, "samples": SAMPLES, "adjust": ADJUST,
          "channel": CHANNEL, "pack": PACK, "bump": BUMP, "counts": COUNTS, "reserve": RESERVE,
          "badges": BADGES, "album": ALBUM, "once": ONCE, "split": SPLIT, "suffixes": SUFFIXES,
          "timers": TIMERS, "batches": BATCHES, "partners": PARTNERS, "freeze": FREEZE, "fine": FINE,
          "clamp": CLAMP, "bands": BANDS, "quotas": QUOTAS, "bins": BINS, "pixels": PIXELS,
          "marked": MARKED, "scan": SCAN, "ticks": TICKS, "press": PRESS, "lines": LINES, "light": LIGHT,
          "prior": PRIOR, "defaults": DEFAULTS, "recent": RECENT, "limit": LIMIT,
          "deposits": DEPOSITS, "turnloop": TURNLOOP, "develop": DEVELOP, "online": ONLINE,
          "inverse": INVERSE, "slices": SLICES, "thermal": THERMAL, "rising": RISING,
          "early": EARLY, "price": PRICE, "ready": READY, "increment": INCREMENT, "admit": ADMIT,
          "unpack": UNPACK, "oneframe": ONEFRAME, "narrow": NARROW, "volume": VOLUME, "cinema": CINEMA,
          "postage": POSTAGE, "fares": FARES}
WORKLOADS = {"forest": FOREST, "inverting": CIRCUIT, "straight": CIRCUIT,
             "cursor": CURSOR, "grouped": GROUPED, "samples": SAMPLES, "invalid": INVALID,
             "adjust": ADJUST, "monotone": MONOTONE, "channel": CHANNEL, "pack": PACK,
             "bump": BUMP, "correct": CORRECT, "counts": COUNTS, "selected": SELECTED,
             "reserve": RESERVE, "stock": STOCK, "badges": BADGES, "closed": CLOSED,
             "album": ALBUM, "spine": SPINE, "once": ONCE, "twice": TWICE,
             "split": SPLIT, "join": JOIN, "suffixes": SUFFIXES, "wrapped": WRAPPED,
             "timers": TIMERS, "valid": VALID, "batches": BATCHES, "reuse": REUSE,
             "control": CONTROL, "recheck": RECHECK, "partners": PARTNERS, "validate": VALIDATE,
             "freeze": FREEZE, "review": REVIEW, "fine": FINE, "coarse": COARSE,
             "clamp": CLAMP, "clean": CLEAN, "bands": BANDS, "exact": EXACT,
             "quotas": QUOTAS, "openings": OPENINGS, "bins": BINS, "picks": PICKS,
             "pixels": PIXELS, "offsets": OFFSETS, "marked": MARKED, "fresh": FRESH,
             "scan": SCAN, "collect": COLLECT, "ticks": TICKS, "fetch": FETCH,
             "press": PRESS, "again": AGAIN, "lines": LINES, "paint": PAINT, "light": LIGHT, "dark": DARK,
             "prior": PRIOR, "ahead": AHEAD, "defaults": DEFAULTS, "branches": BRANCHES,
             "recent": RECENT, "positions": POSITIONS, "limit": LIMIT, "clipped": CLIPPED,
             "deposits": DEPOSITS, "balances": BALANCES,
             "turnloop": TURNLOOP, "turnfold": TURNFOLD,
             "develop": DEVELOP, "expose": EXPOSE, "online": ONLINE, "partial": PARTIAL,
             "inverse": INVERSE, "inverted": INVERTED,
             "slices": SLICES, "items": ITEMS, "thermal": THERMAL, "tuned": TUNED,
             "rising": RISING, "edges": EDGES, "early": EARLY, "last": LAST,
             "price": PRICE, "locate": LOCATE, "ready": READY, "refuse": REFUSE,
             "increment": INCREMENT, "preflight": PREFLIGHT, "admit": ADMIT, "decline": DECLINE,
             "unpack": UNPACK, "incomplete": INCOMPLETE, "oneframe": ONEFRAME, "roll": ROLL,
             "narrow": NARROW, "wide": WIDE, "volume": VOLUME, "loud": LOUD, "cinema": CINEMA, "offscreen": OFFSCREEN,
             "postage": POSTAGE, "refunds": REFUNDS, "fares": FARES, "thresholds": THRESHOLDS}
