#!/usr/bin/env python3
"""Modelo fiel do loop de caso 1986 para gerar vetores dourados (F11).

Le apenas os dados extraidos em `godot/assets/generated/data` e reproduz o
fluxo do binario descompactado: LCG16, grafo de sessao unico, cidade/suspeito/
tesouro no inicio do caso, descricao+movimento+pistas a cada entrada de
cidade, mandado, viagem, investigacao com os draws de audio, relogio com
pausa noturna e desfechos.

Uso:
    python3 -I tools/case_loop_model.py --data godot/assets/generated/data \
        --out build/f11/model_vectors.json
    # Amostra DOSBox com a semente da sessao fixada em 27759 no probe:
    python3 -I tools/case_loop_model.py --seed 27759 --case-state 10802 \
        --out build/f11/dosbox_vectors.json

Sementes sao estados do LCG em um checkpoint. Na captura DOSBox o probe fixa
a leitura do PIT em 27759; o grafo da sessao consome 72 draws e o titulo/sign-on
consome bipes cuja quantidade depende do tempo (3566 na captura), chegando ao
estado 10802 no inicio do caso. Por isso os vetores do caso usam --case-state
como checkpoint, e o grafo usa a semente da sessao.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

ADDEND = 0x9248
MASK16 = 0xFFFF
START_MINUTES = 9 * 60
FIRST_INVESTIGATION_HOURS = 2
MAX_INVESTIGATION_HOURS = 4
MAX_MOVES_FALLBACK = 4
MAX_HOPS = 4
MAX_NEIGHBORS = 4
ATTRIBUTE_ATTEMPTS = 5
WARRANT_FIELDS = 5
CARMEN_THRESHOLD = 13


class Lcg:
    def __init__(self, state: int = 0) -> None:
        self.state = state & MASK16

    def next_u16(self) -> int:
        value = (self.state + ADDEND) & MASK16
        self.state = ((value >> 3) | (value << 13)) & MASK16
        return self.state

    def next_int(self, minimum: int, maximum: int) -> int:
        span = maximum - minimum + 1
        return minimum + (self.next_u16() % span)

    def span(self, count: int) -> int:
        if count <= 0:
            return 0
        return self.next_int(0, count - 1)


def within_hops(adjacency: list[list[int]], candidate: int, source: int, hops: int) -> bool:
    if candidate == source:
        return True
    if hops <= 0:
        return False
    return any(within_hops(adjacency, value, source, hops - 1) for value in adjacency[candidate])


def build_graph(rng: Lcg, city_count: int) -> list[list[int]]:
    adjacency: list[list[int]] = [[] for _ in range(city_count)]
    counts = [0] * city_count
    for level in range(1, MAX_NEIGHBORS + 1):
        for city in range(city_count):
            if counts[city] >= level:
                continue
            draw = rng.span(city_count)
            start = (city + draw + 1) % city_count
            candidate = start
            while True:
                if not within_hops(adjacency, candidate, city, MAX_HOPS) and counts[candidate] < level:
                    adjacency[city].append(candidate)
                    counts[city] += 1
                    adjacency[candidate].append(city)
                    counts[candidate] += 1
                    break
                candidate = (candidate + 1) % city_count
                if candidate == start:
                    break
    return adjacency


class Data:
    def __init__(self, data_dir: Path) -> None:
        self.data_dir = data_dir
        index = json.loads((data_dir / "index.json").read_text(encoding="utf-8"))
        self.cities = index["cities"]
        self.stems = [city["stem"] for city in self.cities]
        self.city_data: dict[str, dict] = {}
        for stem in self.stems:
            self.city_data[stem] = json.loads(
                (data_dir / "cities" / f"{stem}.json").read_text(encoding="utf-8")
            )
        self.program = json.loads((data_dir / "program.json").read_text(encoding="utf-8"))
        self.suspects = self.program["suspects"]
        self.ranks = self.program["ranks"]
        self.rank_levels = self.program["rank_levels"]
        self.movement_budget = self.program["movement_budget"]
        self.clue_tables = self.program["clue_tables"]
        self.rng_spans = self.program.get("rng_spans", {})

    def span(self, key: str, fallback: int) -> int:
        return max(int(self.rng_spans.get(key, fallback)), 1)


class Clock:
    def __init__(self) -> None:
        self.minutes = START_MINUTES

    @property
    def day(self) -> int:
        return self.minutes // (24 * 60)

    @property
    def hour(self) -> int:
        return (self.minutes // 60) % 24

    def advance(self, hours: int, overnight: bool) -> bool:
        self.minutes += max(hours, 0) * 60
        while overnight and (self.hour >= 22 or self.hour < 7):
            self.minutes += 9 * 60
        return self.day <= 5 or self.hour <= 16


class CaseEngine:
    def __init__(self, session: "Session", city_index: int, suspect_index: int,
                 actual_suspect: int, solved: int, case_number: int, item: str) -> None:
        self.session = session
        self.data = session.data
        self.rng = session.rng
        self.adjacency = session.adjacency
        self.cities = self.data.cities
        self.clock = Clock()
        self.seed = self.rng.state
        self.city_index = city_index
        self.suspect_index = actual_suspect
        self.drawn_suspect = suspect_index
        self.suspect_city_index = city_index
        self.previous_suspect_city_index = -1
        self.moves_used = 0
        self.move_budget = self.data.movement_budget[min(solved, len(self.data.movement_budget) - 1)]
        self.investigation_hours = FIRST_INVESTIGATION_HOURS
        self.hideout = 0
        self.henchman_flag = False
        self.solved_before = solved
        self.solved_after = solved
        self.case_number = case_number
        self.stolen_item = item
        self.warrant_suspect = -1
        self.outcome = "none"
        self.clues: list[dict] = []
        self.description = ""
        self.enter_city()

    def stem(self, index: int) -> str:
        return self.data.stems[index]

    def city(self, index: int) -> dict:
        return self.data.city_data[self.stem(index)]

    def neighbors(self) -> list[int]:
        return self.adjacency[self.city_index]

    def enter_city(self) -> None:
        city = self.city(self.city_index)
        descriptions = city["descriptions"]
        self.description = descriptions[self.rng.span(len(descriptions))]
        self.move_suspect()
        self.investigation_hours = FIRST_INVESTIGATION_HOURS
        self.generate_clues()
        # 0x120d3: ao entrar na cidade, [0x14]=0xffff e advance_game_clock(0),
        # que aplica a pausa noturna (+9 h) quando a hora e >=22 ou <=6 e
        # marca timeout no fim, como qualquer avanco do relogio.
        if not self.clock.advance(0, True):
            self.finish("timeout")

    def move_suspect(self) -> None:
        if self.city_index != self.suspect_city_index:
            return
        if self.moves_used >= self.move_budget:
            return
        self.henchman_flag = self.moves_used != 0
        self.moves_used += 1
        neighbors = self.neighbors()
        count = len(neighbors)
        draw = self.rng.span(count)
        candidate = neighbors[draw]
        remaining = count
        while candidate == self.previous_suspect_city_index and remaining > 1:
            draw = (draw + 1) % count
            candidate = neighbors[draw]
            remaining -= 1
        self.previous_suspect_city_index = self.suspect_city_index
        self.suspect_city_index = candidate

    def generate_clues(self) -> None:
        self.clues = []
        suspect_city = self.city(self.suspect_city_index)
        current_city = self.city(self.city_index)
        candidates = list(suspect_city["available_clue_categories"])
        required = list(current_city["available_clue_categories"])
        for category_position in range(1, 4):
            category = self.pick_category(candidates, required)
            if category <= 0:
                break
            role_table = self.data.clue_tables["roles"][category - 1]
            role = role_table[self.rng.span(len(role_table))]
            text_draws = [role]
            if self.city_index == self.previous_suspect_city_index:
                templates = self.data.clue_tables["at_previous_city"]
                text_draws.append(templates[self.rng.span(len(templates))])
                phrases = suspect_city["clues"][str(category)]
                text_draws.append(phrases[self.rng.span(len(phrases))])
                self.attribute_clue(category)
            elif self.city_index == self.suspect_city_index:
                templates = self.data.clue_tables["at_suspect_city"]
                text_draws.append(templates[self.rng.span(len(templates))])
            self.clues.append({
                "position": category_position,
                "category": category,
                "location": self.data.clue_tables["locations"][category - 1],
                "role": role,
            })
        if self.city_index == self.suspect_city_index:
            self.hideout = self.rng.next_int(0, 2) + 1

    def pick_category(self, candidates: list[int], required: list[int]) -> int:
        count = len(candidates)
        if count == 0 or not required:
            return 0
        index = self.rng.span(count)
        for _scan in range(count):
            value = int(candidates[index])
            if value != 0 and value in required:
                candidates[index] = 0
                return value
            index = (index + 1) % count
        return 0

    def attribute_clue(self, category: int) -> None:
        thresholds = self.data.clue_tables["attribute_thresholds"]
        phrases = self.data.clue_tables["attribute_phrases"]
        attribute = self.rng.span(len(thresholds))
        chosen = -1
        for _attempt in range(ATTRIBUTE_ATTEMPTS):
            threshold = int(thresholds[attribute][category - 1])
            if threshold >= self.rng.next_int(0, 256):
                chosen = attribute
                break
            attribute = (attribute + 1) % len(thresholds)
        if chosen < 0:
            return
        value = int(self.data.suspects[self.suspect_index]["attributes"][chosen])
        if value <= 0 or value - 1 >= len(phrases[chosen]):
            return
        values = phrases[chosen][value - 1]
        if values:
            self.rng.span(len(values))

    def warrant_for(self, suspect_index: int) -> dict:
        suspect = self.data.suspects[suspect_index]
        wanted = [int(suspect["sex"])] + [int(value) for value in suspect["attributes"][:4]]
        matches = []
        for index, candidate in enumerate(self.data.suspects):
            fields = [int(candidate["sex"])] + [int(value) for value in candidate["attributes"][:4]]
            if fields == wanted:
                matches.append(index)
        self.warrant_suspect = matches[0] if len(matches) == 1 else -1
        self.clock.advance(3, True)
        return {"matches": matches, "warrant_index": self.warrant_suspect}

    def travel_hours(self, destination: int) -> int:
        origin = self.city(self.city_index)["city"]
        target = self.city(destination)["city"]
        delta = abs(int(target["map_a"]) - int(origin["map_a"]))
        delta += abs(int(target["map_b"]) - int(origin["map_b"]))
        return delta // 50 + 3

    def travel(self, destination: int) -> bool:
        if destination not in self.neighbors():
            return False
        hours = self.travel_hours(destination)
        self.city_index = destination
        if not self.clock.advance(hours, False):
            self.finish("timeout")
            return True
        self.enter_city()
        return True

    def investigate(self, location: int) -> str:
        if location == self.hideout and self.hideout > 0:
            self.resolve_arrest()
            return "arrest"
        hours = self.investigation_hours
        if self.investigation_hours < MAX_INVESTIGATION_HOURS:
            self.investigation_hours += 1
        henchman_sound = False
        if self.city_index == self.previous_suspect_city_index:
            henchman_sound = self.henchman_flag
            self.henchman_flag = False
        if not self.clock.advance(hours, True):
            pass
        if self.city_index == self.suspect_city_index:
            self.rng.span(self.data.span("investigate_intro_suspect", 2))
            self.rng.span(self.data.span("investigate_group_1", 3))
        elif henchman_sound:
            self.rng.span(self.data.span("investigate_group_2", 3))
            self.rng.span(self.data.span("investigate_intro_previous", 2))
        if self.clock.day > 5 and self.clock.hour > 16:
            self.finish("timeout")
            return "timeout"
        if self.city_index == self.suspect_city_index:
            return "suspect_fled"
        return "henchman" if henchman_sound and self.moves_used <= 2 else "suspicious"

    def resolve_arrest(self) -> None:
        if self.warrant_suspect == self.suspect_index:
            if self.suspect_index == 0:
                self.finish("carmen")
            else:
                self.solved_after = self.solved_before + 1
                self.finish("success")
        elif self.warrant_suspect < 0:
            self.finish("no_warrant")
        else:
            self.finish("wrong_suspect")

    def finish(self, outcome: str) -> None:
        self.outcome = outcome

    def rank_level(self, solved: int | None = None) -> int:
        value = self.solved_after if solved is None else solved
        return int(self.data.rank_levels[min(value, len(self.data.rank_levels) - 1)])

    def snapshot(self) -> dict:
        return {
            "case_number": self.case_number,
            "seed": self.seed,
            "city": self.stem(self.city_index),
            "description": self.description,
            "suspect_drawn": self.drawn_suspect,
            "suspect": self.suspect_index,
            "suspect_city": self.stem(self.suspect_city_index),
            "previous_city": self.stem(self.previous_suspect_city_index)
            if self.previous_suspect_city_index >= 0 else "",
            "moves_used": self.moves_used,
            "move_budget": self.move_budget,
            "clock_minutes": self.clock.minutes,
            "clues": [
                {"category": clue["category"], "location": clue["location"]}
                for clue in self.clues
            ],
            "hideout": self.hideout,
            "outcome": self.outcome,
            "solved_after": self.solved_after,
            "rank_level": self.rank_level(),
        }


class Session:
    def __init__(self, data: Data, seed: int, case_state: int | None = None) -> None:
        self.data = data
        self.rng = Lcg(seed)
        self.adjacency = build_graph(self.rng, len(data.cities))
        self.case_number = 1
        if case_state is not None:
            # Checkpoint de inicio de caso: na captura DOSBox o probe fixa a
            # semente da sessao em 27759, o grafo consome 72 draws e o titulo/
            # sign-on consome 3566 bipes (dependem do tempo), chegando ao
            # estado 10802. O vetor do caso fixa esse estado.
            self.rng = Lcg(case_state)
        self.draw_case()

    def draw_case(self) -> None:
        # 0x10c64-0x10c76: cidade = no (draw + 1) da lista ciclica.
        drawn = self.rng.span(len(self.data.cities))
        self.city_index = (drawn + 1) % len(self.data.cities)
        suspect_table_index = self.rng.span(len(self.data.suspects) - 1)
        self.drawn_suspect = suspect_table_index + 1
        item_city = self.data.city_data[self.data.stems[self.city_index]]
        self.item = item_city["items"][self.rng.span(len(item_city["items"]))]
        self.seed = self.rng.state

    def begin_case(self, solved: int, detective: str = "TESTER") -> CaseEngine:
        actual = 0 if solved >= CARMEN_THRESHOLD else self.drawn_suspect
        return CaseEngine(
            self,
            self.city_index,
            self.drawn_suspect,
            actual,
            solved,
            self.case_number,
            self.item,
        )


def bfs(adjacency: list[list[int]], start: int, goal: int) -> list[int]:
    previous = {start: -1}
    queue = [start]
    head = 0
    while head < len(queue):
        node = queue[head]
        head += 1
        if node == goal:
            break
        for neighbor in adjacency[node]:
            if neighbor not in previous:
                previous[neighbor] = node
                queue.append(neighbor)
    if goal not in previous:
        return []
    path = []
    cursor = goal
    while cursor != -1:
        path.append(cursor)
        cursor = previous[cursor]
    path.reverse()
    return path


def follow(engine: CaseEngine) -> bool:
    guard = 0
    while guard < 30 and engine.outcome == "none":
        guard += 1
        if engine.city_index == engine.suspect_city_index and engine.hideout > 0:
            return True
        path = bfs(engine.adjacency, engine.city_index, engine.suspect_city_index)
        if len(path) < 2:
            return False
        engine.travel(path[1])
    return engine.city_index == engine.suspect_city_index and engine.hideout > 0


def unique_warrant(engine: CaseEngine, suspect_index: int) -> bool:
    result = engine.warrant_for(suspect_index)
    return result["warrant_index"] == suspect_index


def run_success(session: Session, solved: int, actual: int | None = None) -> CaseEngine:
    engine = session.begin_case(solved)
    target = engine.suspect_index if actual is None else actual
    if not unique_warrant(engine, target):
        return engine
    if not follow(engine):
        return engine
    engine.investigate(engine.hideout)
    return engine


class StandaloneSession:
    """Equivalente ao atalho `Engine.start`: grafo proprio, sem draws de caso."""

    def __init__(self, data: Data, seed: int) -> None:
        self.data = data
        self.rng = Lcg(seed)
        self.adjacency = build_graph(self.rng, len(data.cities))


def standalone(data: Data, seed: int, stem: str, suspect: int, solved: int) -> CaseEngine:
    session: Session = object.__new__(Session)
    session.data = data
    session.rng = Lcg(seed)
    session.adjacency = build_graph(session.rng, len(data.cities))
    city_index = data.stems.index(stem)
    return CaseEngine(session, city_index, suspect, suspect, solved, 1, "")


def standalone_success(data: Data, seed: int, stem: str, suspect: int, solved: int) -> CaseEngine:
    engine = standalone(data, seed, stem, suspect, solved)
    unique_warrant(engine, suspect)
    if follow(engine):
        engine.investigate(engine.hideout)
    return engine


def standalone_timeout(data: Data, seed: int, stem: str, suspect: int, solved: int) -> CaseEngine:
    engine = standalone(data, seed, stem, suspect, solved)
    hops = 0
    while engine.outcome == "none" and hops < 400:
        hops += 1
        neighbors = engine.neighbors()
        if not neighbors:
            break
        engine.travel(neighbors[0])
    return engine


def run_outcomes(seed: int, solved: int, case_state: int | None = None) -> dict:
    data = Data(DATA_DIR)

    session = Session(data, seed, case_state)
    success = run_success(session, solved)
    success_vector = success.snapshot()

    no_warrant_session = Session(data, seed, case_state)
    no_warrant = no_warrant_session.begin_case(solved)
    no_warrant.clock.advance(3, True)
    if follow(no_warrant):
        no_warrant.investigate(no_warrant.hideout)
    no_warrant_vector = no_warrant.snapshot()

    wrong_session = Session(data, seed, case_state)
    wrong = wrong_session.begin_case(solved)
    wrong_target = -1
    for candidate in range(2, len(data.suspects)):
        probe_session = Session(data, seed, case_state)
        probe = probe_session.begin_case(solved)
        if unique_warrant(probe, candidate):
            wrong_target = candidate
            wrong = probe
            break
    if wrong_target > 0 and follow(wrong):
        wrong.investigate(wrong.hideout)
    wrong_vector = wrong.snapshot()

    carmen_session = Session(data, 11)
    carmen = run_success(carmen_session, CARMEN_THRESHOLD)
    carmen_vector = carmen.snapshot()

    timed_session = Session(data, 7)
    timed = timed_session.begin_case(0)
    hops = 0
    while timed.outcome == "none" and hops < 400:
        hops += 1
        neighbors = timed.neighbors()
        if not neighbors:
            break
        timed.travel(neighbors[0])
    timeout_vector = timed.snapshot()

    return {
        "seed": seed,
        "success": success_vector,
        "no_warrant": no_warrant_vector,
        "wrong_suspect": wrong_vector,
        "carmen": carmen_vector,
        "timeout": timeout_vector,
    }


DATA_DIR = Path("godot/assets/generated/data")


def main(argv: list[str] | None = None) -> int:
    global DATA_DIR
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=DATA_DIR)
    parser.add_argument("--out", type=Path, default=Path("build/f11/model_vectors.json"))
    parser.add_argument("--seed", type=int, default=1986)
    parser.add_argument("--case-state", type=int, default=None,
                        help="estado do LCG no checkpoint de inicio de caso")
    args = parser.parse_args(argv)
    DATA_DIR = args.data

    data = Data(args.data)
    session = Session(data, args.seed, args.case_state)
    initial = session.begin_case(0)
    vectors = {
        "format": "carmen-sandiego-remake/f11-model-vectors",
        "format_version": 1,
        "seed": args.seed,
        "case_state": args.case_state,
        "graph": session.adjacency,
        "case_seed": session.seed,
        "city": data.stems[session.city_index],
        "drawn_suspect": session.drawn_suspect,
        "item": session.item,
        "initial_case": initial.snapshot(),
        "outcomes_1986": run_outcomes(args.seed, 0, args.case_state),
    }

    replay = Session(data, args.seed, args.case_state)
    replay_engine = replay.begin_case(0)
    vectors["replay_matches"] = replay_engine.snapshot() == initial.snapshot()

    # Proximo caso da mesma sessao: mesmo LCG/grafo, novos draws.
    session.case_number = 2
    session.draw_case()
    vectors["second_case"] = {
        "case_seed": session.seed,
        "city": data.stems[session.city_index],
        "drawn_suspect": session.drawn_suspect,
        "item": session.item,
    }
    vectors["graph_unchanged"] = session.adjacency == vectors["graph"]
    vectors["standalone_1986"] = standalone(data, 1986, "athens", 1, 0).snapshot()
    vectors["standalone_success"] = standalone_success(data, 1986, "athens", 1, 0).snapshot()
    vectors["standalone_carmen"] = standalone_success(data, 11, "athens", 0, 13).snapshot()
    vectors["standalone_no_promotion"] = standalone_success(data, 1986, "athens", 1, 5).snapshot()
    vectors["standalone_timeout"] = standalone_timeout(data, 7, "athens", 1, 0).snapshot()

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(vectors, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"vetores={args.out}")
    print(
        "cidade=%s suspeito=%d item=%s graph_hash=%d"
        % (vectors["city"], vectors["drawn_suspect"], vectors["item"], hash(json.dumps(vectors["graph"])))
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
