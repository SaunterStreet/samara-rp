#!/usr/bin/env python3
"""Deterministic offline pacing model; reads the runtime's sole economy config."""
import argparse
import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = json.loads(re.search(r"\[==\[\s*(.*?)\s*\]==\]", (ROOT / "src/server/game/EconomyConfig.luau").read_text(), re.S)[1])
REWARDS = {
    key: (int(money), int(xp))
    for key, money, xp in re.findall(
        r'\bId = "(\w+)"[\s\S]*?\bMoney = (\d+),\s*XP = (\d+)',
        (ROOT / "src/server/game/QuestLine.luau").read_text(),
    )
}
# This optional solo claim needs two completed operations. Social and transit awards
# depend on other activities and are kept out of both wage-only and solo work runs.
daily_config = (ROOT / "src/server/game/DailyQuestConfig.luau").read_text()
work_task = re.search(r'Id = "Work",\s*Target = (\d+),.*?Reward = rewards\.(\w+)', daily_config, re.S)
DAILY_XP_DIVISOR = int(re.search(r"XP = money / (\d+)", daily_config)[1])
DAILY_WORK_COUNT = int(work_task[1])
DAILY_WORK_MONEY = int(re.search(rf'\b{work_task[2]} = reward\((\d+),', daily_config)[1])

# Newcomer forecast, in elapsed seconds. Passport includes the starter phone.
QUESTS = [(20, "Arrival"), (100, "Passport"), (101, "Phone"), (180, "Bank"), (330, "FirstJob"), (1010, "LicenseB")]
PAUSES = [(0, 210), (810, 1010)]  # station and bank, then driving school


def level(xp):
    return sum(xp >= threshold for threshold in CONFIG["Thresholds"])


def rank(minutes):
    return next(t for t in reversed(CONFIG["Ranks"]) if minutes >= t["Minutes"])


def operation_pay(kind, xp, completed_minutes, carry=0):
    cfg = CONFIG["Operations"][kind]
    rate = CONFIG["TargetPerMinute"] * (100 + CONFIG["PremiumPercent"][kind]) / 100
    base = math.floor(rate * cfg["CycleSeconds"] / 60 + .5)
    bonus = rank(completed_minutes)["Bonus"]
    scaled = math.floor(base * (level(xp) + 9) * (100 + bonus) * 6 / 100 + .5)
    return divmod(scaled + carry, 60)


def simulate(kind, claim_daily_work=False):
    xp, balance, work, quest_index, operations, carry = 0, 1000, 0, 0, 0, 0
    car = apartment = None
    op = CONFIG["Operations"][kind]
    for second in range(1, 8 * 3600 + 1):
        if second % 60 == 0:
            xp += CONFIG["ActivityMinuteXP"]
        while quest_index < len(QUESTS) and second >= QUESTS[quest_index][0]:
            money, reward = REWARDS[QUESTS[quest_index][1]]
            xp += reward
            balance += money
            quest_index += 1
        if not any(start <= second < end for start, end in PAUSES):
            work += 1
            if work >= op["CycleSeconds"]:
                work -= op["CycleSeconds"]
                wage, carry = operation_pay(kind, xp, operations * op["CycleSeconds"] / 60, carry)
                balance += wage
                xp += op["XP"]
                operations += 1
                if claim_daily_work and operations == DAILY_WORK_COUNT:
                    balance += DAILY_WORK_MONEY
                    xp += DAILY_WORK_MONEY // DAILY_XP_DIVISOR
        if car is None and second >= 1010 and balance >= CONFIG["Cars"]["volna"]:
            car = second / 60
            balance -= CONFIG["Cars"]["volna"]
            money, reward = REWARDS["Bought"]
            balance += money
            xp += reward
        if car is not None and balance >= CONFIG["Homes"]["Panel"]["Buy"]:
            apartment = second / 60
            break
    return car, apartment


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--daily-work", action="store_true", help="claim the solo daily work goal once it is complete")
    args = parser.parse_args()
    assert [r["Bonus"] for r in CONFIG["Ranks"]] == [10, 20, 30]
    assert CONFIG["LivePassengerBonus"] > 0
    by_job = CONFIG["PremiumPercent"]
    for job in ("Courier", "FactorySort", "FactoryPack", "construction"):
        assert by_job[job] == 0
    for job in ("Taxi", "Bus", "Trolley", "Tram", "CarCourier", "mechanic", "Minibus"):
        assert 20 <= by_job[job] <= 60
    prices = [CONFIG["Homes"][tier] for tier in ("Dorm", "Panel", "Modern", "House")]
    assert all(0 < row["Rent"] < row["Buy"] for row in prices)
    assert [row["Buy"] for row in prices] == sorted(row["Buy"] for row in prices)
    for kind in ("Courier", "FactorySort", "FactoryPack", "construction"):
        car, flat = simulate(kind, args.daily_work)
        if args.check:
            with_bonus, flat_with_bonus = simulate(kind, True)
            assert 16 <= with_bonus <= car and 120 <= flat_with_bonus <= flat
        assert car is not None and 16 <= car <= 25, (kind, car)
        assert flat is not None and 120 <= flat <= 180, (kind, flat)
        if not args.check:
            print(f"{kind}: first car {car:.2f} min; owned panel flat after purchasing car {flat:.2f} min")
    if args.check:
        print("PASS career ladder, ranks, housing prices; four starter careers reach car in 16–25 and flat in 120–180 minutes")
    else:
        print("Job | premium | level 1: trainee / experienced / master (rubles per minute)")
        for kind, premium in by_job.items():
            rate = CONFIG["TargetPerMinute"] * (1 + premium/100)
            print(kind, premium, [round(rate * (1+r["Bonus"]/100),1) for r in CONFIG["Ranks"]])


if __name__ == "__main__":
    main()
