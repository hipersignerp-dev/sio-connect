# Reading leaderboard: weekly points, reset every Monday. Everyone ranked by this week's points:
#   10 for each day read, a daily streak bonus (+2 at a 3-day streak, +4 at 7, +6 at 14, +10 at 30 or more),
#   and +20 for reading all 7 days of the week. Three views: everyone, my unit, my friends.
#   My own rank is always returned, and last week's top three for everyone.
# @include journey
m = ctx["member"]
if not m:
    frappe.throw(_("Your student record is not set up yet."))
rows = frappe.db.sql("""select d.member, d.day from `tabSIO Streak Day` d
    join `tabSIO Member` x on x.name = d.member
    where d.activity = 'Reading' and ((x.status = 'Active' and ifnull(x.hide_games, 0) = 0) or x.name = %s)""", (m.name,))
days = {}
for r in rows:
    days.setdefault(r[0], []).append(r[1])
if m.name not in days:
    days[m.name] = []
info = {}
for x in frappe.get_all("SIO Member", filters={"name": ["in", list(days.keys())]},
                        fields=["name", "full_name", "username", "photo", "unit"]):
    info[x.name] = x
POINTS_DAY = 10
PERFECT_WEEK = 20


def streak_bonus(n):
    if n >= 30:
        return 10
    if n >= 14:
        return 6
    if n >= 7:
        return 4
    if n >= 3:
        return 2
    return 0


today = jday(frappe.utils.nowdate())
monday = jday(week_key(today))
last_monday = frappe.utils.add_days(monday, -7)


def week_points(have, start):
    # have: set of "YYYY-MM-DD" days read; start: the Monday of the week
    pts = 0
    n_days = 0
    for i in range(7):
        d = jday(frappe.utils.add_days(start, i))
        if d > today:
            break
        if str(d) not in have:
            continue
        n_days = n_days + 1
        run = 0
        x = d
        while str(x) in have:
            run = run + 1
            x = jday(frappe.utils.add_days(x, -1))
        pts = pts + POINTS_DAY + streak_bonus(run)
    if n_days == 7:
        pts = pts + PERFECT_WEEK
    return {"points": pts, "days": n_days}


people = []
last_week = []
for mid in days:
    have = set([str(jday(d)) for d in days[mid]])
    s = streak_from_days(days[mid], True)
    w = week_points(have, monday)
    lw = week_points(have, last_monday)
    x = info.get(mid) or {}
    people.append({"member": mid, "full_name": x.get("full_name"), "username": x.get("username"),
                   "photo": x.get("photo"), "unit": x.get("unit"), "streak": s["current"], "best": s["best"],
                   "total": len(have), "today": s["today"], "me": mid == m.name,
                   "points": w["points"], "week_days": w["days"], "bonus": streak_bonus(s["current"])})
    if lw["points"] > 0:
        last_week.append({"member": mid, "full_name": x.get("full_name"), "photo": x.get("photo"),
                          "points": lw["points"], "me": mid == m.name})
people = sorted(people, key=lambda p: (-p["points"], -p["streak"], p["full_name"] or ""))
last_week = sorted(last_week, key=lambda p: (-p["points"], p["full_name"] or ""))[:3]
active = frappe.db.count("SIO Member", {"status": "Active", "hide_games": 0})


def board(lst, limit, out_of):
    mine = None
    for i in range(len(lst)):
        lst[i]["rank"] = i + 1
        if lst[i]["me"]:
            mine = lst[i]
    if mine and mine["points"] == 0:
        mine["rank"] = len([p for p in lst if p["points"] > 0]) + 1
    top = [p for p in lst if p["points"] > 0][:limit]
    return {"top": top, "me": mine, "out_of": out_of}


circle = set(friend_ids(m.name) + [m.name])
unit_people = [dict(p) for p in people if m.unit and p["unit"] == m.unit]
unit_count = frappe.db.count("SIO Member", {"status": "Active", "unit": m.unit}) if m.unit else 0
frappe.response["message"] = {
    "everyone": board([dict(p) for p in people], 100, max(active, len(people))),
    "unit": board(unit_people, 50, max(unit_count, len(unit_people))),
    "friends": board([dict(p) for p in people if p["member"] in circle], 100, len(circle)),
    "unit_name": m.unit,
    "last_week": last_week,
    "week_start": str(monday),
    "resets_in_days": 7 - today.weekday(),
    "rules": {"day": POINTS_DAY, "perfect_week": PERFECT_WEEK,
              "bonus": [[3, 2], [7, 4], [14, 6], [30, 10]]},
}
