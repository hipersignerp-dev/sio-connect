ctx = run_script("SIO lib ctx").sio_ctx
if ctx["user"] == "Guest":
    frappe.throw(_("Please sign in."), frappe.AuthenticationError)
args = frappe.form_dict
SCOPE_UNITS = ctx["units"]  # None = every unit, else the units this person may see


def in_scope(u):
    return SCOPE_UNITS is None or (u in SCOPE_UNITS)


def scope_list():
    return SCOPE_UNITS or ["__none__"]

# Home feed: recent programme photos that my friends or I are tagged in (newest first), with who is in each.
# --- journey helpers (shared): streaks, badges, friends ---
def jday(d):
    return frappe.utils.getdate(d)


def week_key(d):
    # Monday of the week a date falls in
    d = jday(d)
    return str(frappe.utils.add_days(d, -d.weekday()))


def streak_from_days(days, freeze=False):
    # days: dates something was done. current = run ending today (or yesterday, so it isn't lost before
    # today's turn); best = longest run ever. With freeze, one missed single day per week is forgiven
    # (a "streak freeze") so one busy day doesn't wipe out weeks of reading.
    have = set([str(jday(d)) for d in days])
    today = jday(frappe.utils.nowdate())
    d = today
    if str(d) not in have:
        d = frappe.utils.add_days(d, -1)
    cur = 0
    frozen = []
    used = set()
    while True:
        if str(jday(d)) in have:
            cur = cur + 1
        elif freeze and week_key(d) not in used and str(jday(frappe.utils.add_days(jday(d), -1))) in have:
            used.add(week_key(d))
            frozen.append(str(jday(d)))
        else:
            break
        d = frappe.utils.add_days(jday(d), -1)
    best = 0
    run = 0
    prev = None
    for x in sorted([jday(s) for s in have]):
        if prev is not None and frappe.utils.date_diff(x, prev) == 1:
            run = run + 1
        else:
            run = 1
        if run > best:
            best = run
        prev = x
    if cur > best:
        best = cur
    this_week = week_key(today)
    return {"current": cur, "best": best, "today": str(today) in have, "frozen": frozen,
            "freeze_left": 0 if (this_week in used) else 1,
            "week_days": len([x for x in have if week_key(x) == this_week])}


def member_days(member, activity):
    return [r[0] for r in frappe.db.sql(
        "select distinct day from `tabSIO Streak Day` where member = %s and activity = %s", (member, activity))]


POTS = ["blue", "green", "red", "purple", "orange", "teal", "pink", "gold"]


def reading_series():
    # the daily readings in series order: themed weeks, then the order inside each week
    rows = frappe.get_all("SIO Daily Reading", filters={"active": 1},
                          fields=["name", "kind", "reference", "text_en", "text_ml", "text_ar", "lesson_en", "lesson_ml", "audio",
                                  "filled_from_quran_api", "ml_audio", "series_week", "series_title", "series_title_ml", "series_emoji",
                                  "sort_order", "q1", "q1_answer", "q1_wrong_1", "q1_wrong_2",
                                  "q2", "q2_answer", "q2_wrong_1", "q2_wrong_2"])
    rows.sort(key=lambda r: (r.series_week or 999, r.sort_order or 0))
    weeks = []
    for i in range(len(rows)):
        r = rows[i]
        w = r.series_week or 0
        if not weeks or weeks[-1]["week"] != w:
            weeks.append({"week": w, "title": r.series_title or "", "title_ml": r.series_title_ml or "",
                          "emoji": r.series_emoji or "", "start": i, "size": 0})
        weeks[-1]["size"] = weeks[-1]["size"] + 1
    return {"rows": rows, "weeks": weeks}


def series_state(member, rows, weeks):
    # how far this person is: lessons done (days read, ever), today's lesson, weeks (chests) completed
    days = member_days(member, "Reading")
    done = len(days)
    today = frappe.utils.getdate(frappe.utils.nowdate())
    read_today = today in [frappe.utils.getdate(d) for d in days]
    pos = done - 1 if read_today else done
    n = len(rows) or 1
    completed = (done // n) * len(weeks) + len([w for w in weeks if w["start"] + w["size"] <= done % n])
    return {"done": done, "pos": max(pos, 0), "read_today": read_today, "length": len(rows),
            "completed_weeks": completed, "pots_unlocked": min(len(POTS), 1 + completed)}


def attendance_streak(member):
    # meetings in a row (most recent completed meetings this person was on the list for) where they were present
    rows = frappe.db.sql(
        """select a.status from `tabSIO Meeting Attendance` a join `tabSIO Meeting` m on m.name = a.parent
        where a.member = %s and m.status = 'Completed'
        order by m.meeting_date desc, m.meeting_time desc limit 60""", member)
    n = 0
    for r in rows:
        if r[0] == "Present":
            n = n + 1
        else:
            break
    present = len([r for r in rows if r[0] == "Present"])
    return {"current": n, "present": present}


def quiz_streak(member, area):
    today = frappe.utils.nowdate()
    quizzes = frappe.db.sql(
        """select name, ends_on from `tabSIO Quiz` where starts_on <= %s
        and (ifnull(area, '') = '' or area = %s) order by starts_on desc limit 52""", (today, area or "__none__"))
    done = set([r[0] for r in frappe.db.sql("select quiz from `tabSIO Quiz Attempt` where member = %s", member)])
    n = 0
    for q in quizzes:
        if q[0] in done:
            n = n + 1
        elif str(q[1]) >= today:
            continue  # still open: not missed yet
        else:
            break
    return {"current": n, "taken": len(done)}


def friend_ids(member):
    rows = frappe.db.sql(
        """select requester, addressee from `tabSIO Friend` where status = 'Accepted'
        and (requester = %s or addressee = %s)""", (member, member))
    return [r[1] if r[0] == member else r[0] for r in rows]


def friend_state(me_name, other):
    r = frappe.db.sql(
        """select name, requester, status from `tabSIO Friend`
        where (requester = %s and addressee = %s) or (requester = %s and addressee = %s) limit 1""",
        (me_name, other, other, me_name), as_dict=True)
    if not r:
        return {"state": "none", "request": None}
    r = r[0]
    if r.status == "Accepted":
        return {"state": "friends", "request": r.name}
    return {"state": "sent" if r.requester == me_name else "received", "request": r.name}


def duo_streak(a, b):
    da = set([str(jday(d)) for d in member_days(a, "Reading")])
    both = [d for d in member_days(b, "Reading") if str(jday(d)) in da]
    return streak_from_days(both)


def card(m):
    return {"member": m.name, "full_name": m.full_name, "username": m.get("username"), "photo": m.get("photo"),
            "unit": m.get("unit"), "member_role": m.get("member_role")}


def can_see_phone(viewer, target, friends=None):
    # viewer: my SIO Member row (or None); target: a row with name, unit, phone_visibility.
    # Leaders who can see the member list always can; otherwise the person's own choice decides.
    if not viewer or not target:
        return False
    if viewer.name == target.get("name"):
        return True
    if ctx["caps"].get("view_members") and (SCOPE_UNITS is None or target.get("unit") in SCOPE_UNITS):
        return True
    v = target.get("phone_visibility") or "Leaders only"
    if v == "All members":
        return True
    if v == "My unit":
        return bool(viewer.unit) and viewer.unit == target.get("unit")
    if v == "Friends":
        f = friends if friends is not None else set(friend_ids(viewer.name))
        return target.get("name") in f
    return False


def about(r):
    # the "who they are" fields for cards and profiles
    return {"life_stage": r.get("life_stage"), "profession": r.get("profession"), "workplace": r.get("workplace"),
            "current_city": r.get("current_city"), "campus": r.get("campus"), "course": r.get("course"),
            "home_town": r.get("home_town"), "mentor_topics": r.get("mentor_topics")}


BADGES = [
    # code, title, icon, what it takes. Kept to five that mean something (no attendance or giving badges).
    ("reader_7", "One week strong", "local_fire_department", "Read the daily ayah 7 days in a row"),
    ("reader_30", "Thirty days", "whatshot", "Read the daily ayah 30 days in a row"),
    ("first_programme", "First programme", "event_available", "Join your first SIO programme"),
    ("volunteer", "Volunteer", "volunteer_activism", "Finish a task for a programme"),
    ("quiz_full", "Full marks", "emoji_events", "Get every answer right in a weekly quiz"),
]


def badges_for(m):
    name = m.name
    reading = streak_from_days(member_days(name, "Reading"), True)
    att = attendance_streak(name)
    qs = quiz_streak(name, m.get("area"))
    full = frappe.db.sql("select count(*) from `tabSIO Quiz Attempt` where member = %s and score = total and total > 0",
                         name)[0][0]
    regs = frappe.db.count("SIO Event Registration", {"member": name, "status": ["!=", "Cancelled"]})
    tasks = frappe.db.count("SIO Event Task", {"assigned_to": name, "status": "Done"})
    paid = frappe.db.sql("select count(*) from `tabSIO Collection Entry` where contributor_member = %s and paid_amount > 0",
                         name)[0][0]
    invited = frappe.db.count("SIO Member", {"invited_by": name})
    friends = len(friend_ids(name))
    have = {
        "reader_3": (reading["best"], 3), "reader_7": (reading["best"], 7), "reader_30": (reading["best"], 30),
        "first_programme": (regs, 1), "meetings_10": (att["present"], 10), "attend_4": (att["current"], 4),
        "volunteer": (tasks, 1), "giver": (paid, 1), "quiz_first": (qs["taken"], 1), "quiz_full": (full, 1),
        "quiz_4": (qs["current"], 4), "inviter": (invited, 1), "friends_5": (friends, 5),
    }
    out = []
    for b in BADGES:
        got = have[b[0]]
        out.append({"code": b[0], "title": b[1], "icon": b[2], "how": b[3], "earned": got[0] >= got[1],
                    "progress": min(got[0], got[1]), "goal": got[1]})
    return {"badges": out, "reading": reading, "attendance": att, "quiz": qs, "friends": friends, "invited": invited}
# --- end journey helpers ---
# --- album helpers (shared) ---
def album_visible(a):
    # everyone in the album's area (or everywhere if no area); admins see all
    if SCOPE_UNITS is None:
        return True
    if not a.get("area") or a.get("area") == ctx["area"]:
        return True
    return bool(a.get("unit")) and in_scope(a.get("unit"))


def can_manage_album(a):
    if not ctx["caps"]["manage_events"]:
        return False
    if SCOPE_UNITS is None:
        return True
    if a.get("unit"):
        return in_scope(a.get("unit"))
    return bool(ctx["is_area_lead"]) and a.get("area") == ctx["area"]


def mini(member):
    m = frappe.db.get_value("SIO Member", member, ["name", "full_name", "username", "photo", "unit"], as_dict=True)
    if not m:
        return None
    return {"member": m.name, "full_name": m.full_name, "username": m.username, "photo": m.photo, "unit": m.unit}


def album_photos(album):
    return frappe.get_all("File", filters={"attached_to_doctype": "SIO Album", "attached_to_name": album,
                                   "attached_to_field": ["is", "not set"]},
                          fields=["name", "file_url", "creation"], order_by="creation asc")
REACTIONS = ["❤️", "🔥", "😂", "👏"]


def add_reactions(photos, me):
    # puts "reactions" ({emoji: count}) and "my_reaction" on each photo dict (keyed by File name)
    names = [p["name"] for p in photos]
    by = {}
    if names:
        for r in frappe.get_all("SIO Photo Reaction", filters={"photo": ["in", names]}, fields=["photo", "member", "emoji"]):
            by.setdefault(r.photo, []).append(r)
    for p in photos:
        counts = {}
        mine = None
        for r in by.get(p["name"], []):
            counts[r.emoji] = counts.get(r.emoji, 0) + 1
            if me and r.member == me:
                mine = r.emoji
        p["reactions"] = counts
        p["my_reaction"] = mine
    return photos
# --- end album helpers ---
# --- blocks (shared): people a member has blocked, or who blocked them ---
def blocked_ids(member):
    # both ways: if either has blocked the other, they don't see each other's posts, photos, requests or nudges
    if not member:
        return []
    rows = frappe.db.sql(
        """select if(member = %s, blocked, member) from `tabSIO Block` where member = %s or blocked = %s""",
        (member, member, member))
    return [r[0] for r in rows]
# --- end blocks ---
m = ctx["member"]
out = []
if m:
    who = friend_ids(m.name) + [m.name]
    tags = frappe.get_all("SIO Photo Tag", filters={"member": ["in", who]}, fields=["photo", "album", "creation"],
                          order_by="creation desc", limit=120)
    seen = []
    hidden = set(blocked_ids(m.name))
    for t in tags:
        if t.photo in seen:
            continue
        seen.append(t.photo)
        a = frappe.db.get_value("SIO Album", t.album, ["name", "title", "album_date", "unit", "area"], as_dict=True)
        url = frappe.db.get_value("File", t.photo, "file_url")
        if not a or not url or not album_visible(a):
            continue
        people = []
        me_in = False
        tagged = frappe.get_all("SIO Photo Tag", filters={"photo": t.photo}, pluck="member")
        if hidden and [x for x in tagged if x in hidden]:
            continue
        for x in tagged:
            if x == m.name:
                me_in = True
            c = mini(x)
            if c:
                people.append(c)
        out.append({"name": t.photo, "file_url": url, "album": a.name, "album_title": a.title,
                    "album_date": a.album_date, "tags": people, "me": me_in, "creation": t.creation})
        if len(out) >= 30:
            break
add_reactions(out, m.name if m else None)
frappe.response["message"] = out
