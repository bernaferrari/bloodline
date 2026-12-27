#!/usr/bin/env python3
"""Builds the invented repository used for the pictures in the README.

usage: demo.py EMPTY_FOLDER [--topic]

With --topic the checkout is a clean feature branch, ready to merge or rebase.

Everyone in it is made up. Dates are fixed, so commit IDs repeat.
"""
import os
import subprocess
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

if len(sys.argv) not in (2, 3) or sys.argv[2:] not in ([], ["--topic"]):
    sys.exit(__doc__)
root = Path(sys.argv[1]).resolve()
if root.exists() and any(root.iterdir()):
    sys.exit("Choose an empty folder.")
root.mkdir(parents=True, exist_ok=True)
assets = Path(__file__).resolve().parents[1] / "assets"
clock = datetime(2026, 11, 16, 9, 12, tzinfo=timezone.utc)
PEOPLE = {"ana": "Ana Lima", "theo": "Theo Martin", "jo": "Jo Kim", "mei": "Mei Tanaka", "sam": "Sam Okoro"}


def git(*args, who="ana"):
    stamp = clock.isoformat()
    env = {"PATH": os.environ["PATH"], "HOME": str(root), "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": os.devnull}
    for role in ("AUTHOR", "COMMITTER"):
        env[f"GIT_{role}_NAME"] = PEOPLE[who]
        env[f"GIT_{role}_EMAIL"] = f"{who}@example.invalid"
        env[f"GIT_{role}_DATE"] = stamp
    done = subprocess.run(["git", "-C", str(root), "-c", "core.hooksPath=" + os.devnull, *args],
                          env=env, capture_output=True, text=True, stdin=subprocess.DEVNULL)
    if done.returncode:
        sys.exit(f"git {' '.join(args)}\n{done.stdout}{done.stderr}")
    return done.stdout.strip()


def read(path):
    return (root / path).read_text()


def write(path, text):
    file = root / path
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_text(text.strip("\n") + "\n")


def commit(who, subject, files, hours=29):
    global clock
    for path, text in files.items():
        write(path, text)
        git("add", "--", path)
    clock += timedelta(hours=hours)
    git("commit", "-q", "-m", subject, who=who)


def swap(path, old, new):
    text = read(path)
    if old not in text:
        sys.exit(f"{path} has no {old!r}")
    return text.replace(old, new, 1)


def on(branch, new=False):
    git("switch", "-q", *(["-c"] if new else []), branch)


def merge(branch, subject, who="ana", hours=9):
    global clock
    clock += timedelta(hours=hours)
    on("main")
    git("merge", "-q", "--no-ff", branch, "-m", subject, who=who)


git("init", "-q", "-b", "main")
commit("ana", "Start the orchard planner", {"README.md": "# Orchard\n\nPlans watering for a small fruit farm."})
commit("ana", "Describe beds and crops", {"src/beds.ts": """
export type Crop = 'pear' | 'apple' | 'cherry'

export interface Bed {
  id: string
  crop: Crop
  area: number
}
"""})
commit("theo", "Read the weather station", {"src/station.ts": """
export interface Reading {
  at: Date
  rain: number
  temperature: number
}

export async function latest(url: string): Promise<Reading> {
  const reply = await fetch(url)
  return reply.json()
}
"""})
commit("ana", "Water each bed for half an hour", {"src/irrigation.ts": """
export function wateringMinutes() {
  return 30
}
"""})
on("feature/forecast", True)
commit("mei", "Fetch a five-day forecast", {"src/forecast.ts": """
export const FORECAST_DAYS = 5

export async function forecast(url: string) {
  const reply = await fetch(`${url}?days=${FORECAST_DAYS}`)
  return reply.json()
}
"""})
on("main")
commit("jo", "Give every bed a colour on the map", {"src/map.ts": """
export const colours = {
  pear: '#b7c96a',
  apple: '#d8645a',
  cherry: '#a13a5b',
}
"""})
on("feature/forecast")
commit("mei", "Show the full week at a glance", {"src/forecast.ts": swap("src/forecast.ts", "DAYS = 5", "DAYS = 7")})
merge("feature/forecast", "Merge the weekly forecast")
git("tag", "v1.0")
on("feature/rainfall", True)
commit("theo", "Track rainfall for each day", {"src/rainfall.ts": """
const days = new Map<string, number>()

export function record(day: string, millimetres: number) {
  days.set(day, (days.get(day) ?? 0) + millimetres)
}

export function rainfall(day: string) {
  return days.get(day) ?? 0
}
"""})
on("main")
commit("sam", "Check types before every merge", {"package.json": """
{
  "name": "orchard",
  "scripts": {
    "check": "tsc --noEmit",
    "test": "vitest run"
  }
}
"""})
on("feature/rainfall")
commit("theo", "Keep a year of rainfall",
       {"src/rainfall.ts": swap("src/rainfall.ts", "const days", "export const KEEP_DAYS = 365\nconst days")})
merge("feature/rainfall", "Merge rainfall measurements", "theo")
commit("ana", "Water less after rain", {"src/irrigation.ts": """
import { rainfall } from './rainfall'

export function wateringMinutes(day: string) {
  const rain = rainfall(day)
  return Math.max(0, 30 - rain * 3)
}
"""})
on("design/calendar", True)
commit("jo", "Lay out the season calendar", {"src/calendar.ts": """
export const startOfWeek = 1

export function weeks(from: Date, count: number) {
  return Array.from({ length: count }, (_, week) => {
    const day = new Date(from)
    day.setDate(day.getDate() + week * 7)
    return day
  })
}
"""})
commit("jo", "Mark harvest days in the calendar", {"src/harvest.ts": """
import type { Crop } from './beds'

export const harvestMonth: Record<Crop, number> = {
  cherry: 6,
  pear: 9,
  apple: 10,
}
"""})
on("main")
commit("mei", "Cache the forecast for an hour", {"src/cache.ts": """
const HOUR = 3_600_000
const entries = new Map<string, { at: number; value: unknown }>()

export async function cached<T>(key: string, load: () => Promise<T>) {
  const hit = entries.get(key)
  if (hit && Date.now() - hit.at < HOUR) return hit.value as T
  const value = await load()
  entries.set(key, { at: Date.now(), value })
  return value
}
"""})
(root / "docs").mkdir()
(root / "docs/logo.png").write_bytes((assets / "bloodline.png").read_bytes())
git("add", "docs/logo.png")
commit("jo", "Draw a logo for the planner", {})
merge("design/calendar", "Merge the season calendar", "jo")
git("tag", "v1.1")
on("fix/timeouts", True)
commit("sam", "Give up on a silent weather station", {"src/station.ts": swap(
    "src/station.ts", "fetch(url)", "fetch(url, { signal: AbortSignal.timeout(5_000) })")})
on("main")
commit("ana", "Explain watering in the guide", {"docs/guide.md": """
# Watering guide

Beds are watered in the early morning.
Rain from the last day shortens the next watering.
"""})
merge("fix/timeouts", "Merge the station timeout", "sam")
on("feature/soil-moisture", True)
commit("theo", "Read soil moisture sensors", {"src/moisture.ts": """
export interface Probe {
  bed: string
  moisture: number
}

export async function probes(url: string): Promise<Probe[]> {
  const reply = await fetch(`${url}/probes`)
  return reply.json()
}
"""})
commit("theo", "Set a moisture target for each crop", {"src/targets.ts": """
import type { Crop } from './beds'

export const target: Record<Crop, number> = {
  pear: 0.55,
  apple: 0.6,
  cherry: 0.5,
}
"""})
on("main")
commit("mei", "Warn before a frosty night", {"src/frost.ts": """
import type { Reading } from './station'

export const FROST = 1.5

export function frosty(readings: Reading[]) {
  return readings.some((reading) => reading.temperature <= FROST)
}
"""})
on("feature/soil-moisture")
commit("theo", "Skip beds that are already moist", {"src/moisture.ts": read("src/moisture.ts") + """
export function dry(probe: Probe, target: number) {
  return probe.moisture < target
}
"""})
commit("mei", "Average three readings per probe", {"src/moisture.ts": read("src/moisture.ts") + """
export function average(samples: number[]) {
  const recent = samples.slice(-3)
  return recent.reduce((sum, value) => sum + value, 0) / recent.length
}
"""})
on("main")
on("design/bed-map", True)
commit("jo", "Let growers drag beds on the map", {"src/drag.ts": """
export function snap(value: number, grid = 0.5) {
  return Math.round(value / grid) * grid
}
"""})
on("main")
commit("sam", "Test watering on dry and rainy days", {"src/irrigation.test.ts": """
import { expect, test } from 'vitest'
import { record } from './rainfall'
import { wateringMinutes } from './irrigation'

test('waters for half an hour on a dry day', () => {
  expect(wateringMinutes('2026-12-01')).toBe(30)
})

test('waters less after light rain', () => {
  record('2026-12-02', 4)
  expect(wateringMinutes('2026-12-02')).toBe(18)
})
"""})
commit("ana", "Skip watering after heavy rain", {
    "src/irrigation.ts": """
import { rainfall } from './rainfall'

const MAX_MINUTES = 30
const HEAVY_RAIN = 10

export function wateringMinutes(day: string) {
  const rain = rainfall(day)
  if (rain >= HEAVY_RAIN) return 0

  return Math.max(0, MAX_MINUTES - rain * 3)
}
""",
    "src/irrigation.test.ts": read("src/irrigation.test.ts") + """
test('skips watering after heavy rain', () => {
  record('2026-12-03', 14)
  expect(wateringMinutes('2026-12-03')).toBe(0)
})
"""})

if sys.argv[2:]:
    on("feature/soil-moisture")
    sys.exit()

# Work that was fetched, then unfinished edits: one staged file, two that are not and a new one.
git("remote", "add", "origin", "https://github.com/example/orchard.git")
git("update-ref", "refs/remotes/origin/main", git("rev-parse", "main~1"))
git("update-ref", "refs/remotes/origin/feature/soil-moisture", git("rev-parse", "feature/soil-moisture"))
write("docs/guide.md", swap("docs/guide.md", "shortens the next watering.",
                            "shortens the next watering.\nMore than 10 mm of rain skips it."))
git("add", "docs/guide.md")
write("src/irrigation.ts", """
import type { Bed } from './beds'
import { rainfall } from './rainfall'

const MINUTES_PER_METRE = 1.5
const MAX_MINUTES = 45
const HEAVY_RAIN = 10

export function wateringMinutes(bed: Bed, day: string) {
  const rain = rainfall(day)
  if (rain >= HEAVY_RAIN) return 0

  const wanted = bed.area * MINUTES_PER_METRE
  return Math.max(0, Math.min(MAX_MINUTES, wanted) - rain * 3)
}
""")
write("src/forecast.ts", swap("src/forecast.ts", "DAYS = 7", "DAYS = 10"))
write("notes.md", "Ask Mei about frost sensors for the lower field.")
